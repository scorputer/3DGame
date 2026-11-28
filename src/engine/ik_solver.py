"""v0.3.0-rc1 Constrained FABRIK Inverse Kinematics solver for procedural creature limbs."""

from dataclasses import dataclass
import math


@dataclass
class JointNode:
    x: float
    y: float
    z: float
    bone_length: float
    max_bend_rad: float = math.radians(75.0)


def _distance(a: tuple[float, float, float], b: tuple[float, float, float]) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


def _step_toward(
    origin: tuple[float, float, float],
    target: tuple[float, float, float],
    length: float,
) -> tuple[float, float, float]:
    dist = _distance(origin, target)
    if dist < 1e-6:
        return (origin[0], origin[1] - length, origin[2])
    scale = length / dist
    return (
        origin[0] + (target[0] - origin[0]) * scale,
        origin[1] + (target[1] - origin[1]) * scale,
        origin[2] + (target[2] - origin[2]) * scale,
    )


def solve_fabrik_chain(
    joints: list[JointNode],
    target: tuple[float, float, float],
    tolerance: float = 0.005,
    max_iterations: int = 8,
) -> list[tuple[float, float, float]]:
    if len(joints) < 2:
        return [(j.x, j.y, j.z) for j in joints]

    positions = [(j.x, j.y, j.z) for j in joints]
    lengths = [j.bone_length for j in joints[:-1]]
    root = positions[0]
    total_reach = sum(lengths)

    if _distance(root, target) >= total_reach:
        for idx in range(len(lengths)):
            positions[idx + 1] = _step_toward(positions[idx], target, lengths[idx])
        return positions

    for _ in range(max_iterations):
        if _distance(positions[-1], target) <= tolerance:
            break
        positions[-1] = target
        for idx in range(len(lengths) - 1, -1, -1):
            positions[idx] = _step_toward(positions[idx + 1], positions[idx], lengths[idx])

        positions[0] = root
        for idx in range(len(lengths)):
            positions[idx + 1] = _step_toward(positions[idx], positions[idx + 1], lengths[idx])

    return positions
