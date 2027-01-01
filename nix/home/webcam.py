"""Receive DroidCam MJPEG and keep a fixed camera format during rotation."""

import math
import socket
import struct
import sys
import time

import cv2
import numpy as np


class Orientation:
    def __init__(self, model):
        self.faces = cv2.FaceDetectorYN.create(model, "", (320, 240), 0.75)
        self.features = cv2.SIFT_create(nfeatures=250)
        self.matcher = cv2.BFMatcher()
        self.reference = None
        self.last_match = 0
        self.turns = 1
        self.next_check = 0
        self.candidate = None
        self.matches = 0

    def update(self, image):
        now = time.monotonic()
        if now < self.next_check:
            return self.turns
        self.next_check = now + 0.25
        small = cv2.resize(image, (320, 240), interpolation=cv2.INTER_AREA)
        gray = cv2.cvtColor(small, cv2.COLOR_BGR2GRAY)
        current = self.features.detectAndCompute(gray, None)
        if self.reference is None or now - self.last_match > 4:
            self.reference = current
            self.last_match = now

        # Compare settled views, even if the entire turn happened between frames.
        angle = self.scene_angle(current)
        shift = 0
        if angle is not None:
            self.last_match = now
            nearest = round(angle / 90)
            if abs(angle - nearest * 90) <= 20:
                shift = nearest
        if shift:
            target = (self.turns + shift) % 4
            required = 2
        else:
            target = self.face_turn(small)
            required = 4
        if target is None or target == self.turns:
            self.candidate = None
            return self.turns

        self.matches = self.matches + 1 if target == self.candidate else 1
        self.candidate = target
        if self.matches >= required:
            self.turns = target
            self.reference = current
            self.last_match = now
            self.candidate = None
        return self.turns

    def scene_angle(self, current):
        old, before = self.reference
        new, after = current
        if min(len(old), len(new)) < 10:
            return None
        pairs = self.matcher.knnMatch(before, after, k=2)
        good = [a for a, b in pairs if a.distance < 0.75 * b.distance]
        if len(good) < 10:
            return None
        src = np.float32([old[m.queryIdx].pt for m in good])
        dst = np.float32([new[m.trainIdx].pt for m in good])
        matrix, mask = cv2.estimateAffinePartial2D(src, dst)
        if matrix is None or mask.sum() < max(10, len(good) * 0.6):
            return None
        # Require matches across the scene, not just on a moving subject.
        for points in (src, dst):
            width, height = np.ptp(points[mask.ravel() == 1], axis=0)
            if width < 205 or height < 150:
                return None
        return -math.degrees(math.atan2(matrix[1, 0], matrix[0, 0]))

    def face_turn(self, small):
        # An absolute check recovers from missed turns and a sideways start.
        scores = []
        for turns in range(4):
            upright = np.rot90(small, -turns)
            self.faces.setInputSize(upright.shape[1::-1])
            _, faces = self.faces.detect(upright)
            score = 0
            if faces is not None:
                score = max((face[-1] for face in faces if face[3] >= 36), default=0)
            scores.append(score)
        second, best = sorted(scores)[-2:]
        if best >= 0.85 and best - second >= 0.045:
            return scores.index(best)
        return None


def frames(stream):
    # DroidCam v3 sends a nine-byte header, then length-prefixed JPEGs.
    if stream.read(9)[:4] != struct.pack(">HH", 640, 480):
        raise ValueError("Unexpected DroidCam video header")
    while header := stream.read(4):
        size, = struct.unpack("<I", header)
        if not 0 < size <= 640 * 480 * 3 // 2:
            raise ValueError("Invalid DroidCam frame size")
        data = stream.read(size)
        if len(data) != size:
            return
        image = cv2.imdecode(np.frombuffer(data, np.uint8), cv2.IMREAD_COLOR)
        if image is None or image.shape != (480, 640, 3):
            raise ValueError("Invalid DroidCam image")
        yield image


def orient(image, turns, auto):
    upright = np.rot90(image, -turns)
    if auto and turns % 2:
        scaled = cv2.resize(upright, (360, 480), interpolation=cv2.INTER_AREA)
        return cv2.copyMakeBorder(scaled, 0, 0, 140, 140, cv2.BORDER_CONSTANT)
    return upright


if __name__ == "__main__":
    address, port, mode, model = sys.argv[1:]
    cv2.setNumThreads(1)
    detector = Orientation(model) if mode == "auto" else None
    with socket.create_connection((address, int(port)), timeout=5) as phone:
        phone.sendall(b"CMD /v3/video/jpg/640x480")
        with phone.makefile("rb") as stream:
            for image in frames(stream):
                turns = detector.update(image) if detector else int(mode == "portrait")
                output = orient(image, turns, mode == "auto")
                sys.stdout.buffer.write(cv2.cvtColor(output, cv2.COLOR_BGR2YUV_I420))
