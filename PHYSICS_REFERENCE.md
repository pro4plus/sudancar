# EXACT GAMEPLAY PHYSICS REFERENCE — HILL CLIMB RACING

(User-supplied reference, 2026-12-05. This is the physics target for Mishwar Sudan. Pasted specs are reference data; the scope it adds is the physics tuning + validation work below.)

The vehicle physics and driving experience must closely reproduce the recognizable gameplay feel of the original Hill Climb Racing.

Do not create a generic 2D driving system.

Study the original Hill Climb Racing gameplay videos and observe how vehicles behave on slopes, jumps, landings, and uneven terrain.

Reproduce the following characteristics:

1. The chassis is a dynamic physics body, not a sprite moved manually.
2. Front and rear wheels rotate independently.
3. Both wheels interact physically with the terrain.
4. Suspension connects the wheels to the chassis and compresses under load.
5. The vehicle naturally tilts when climbing steep hills.
6. The vehicle rotates in the air when the player presses acceleration or brake.
7. Landing impacts affect the suspension and chassis rotation.
8. Vehicle momentum continues naturally when the player releases the controls.
9. Uphill acceleration depends on engine power, vehicle mass, wheel traction, and slope.
10. Downhill acceleration is affected by gravity.
11. Wheel traction and suspension determine how the vehicle handles rough surfaces.
12. The vehicle can flip over and crash naturally.
13. Different vehicle models have different handling characteristics.

## CONTROL FEEL

Reproduce the original two-button control concept:

- Right button: accelerate.
- Left button: brake and reverse the engine torque.

In the air:

- Acceleration rotates the vehicle in one direction.
- Brake rotates the vehicle in the opposite direction.

The controls must produce predictable, responsive rotation.

## PHYSICS TUNING

Create a dedicated physics tuning system.

Expose adjustable values for:

- Chassis mass.
- Wheel mass.
- Engine torque.
- Wheel angular speed.
- Suspension stiffness.
- Suspension damping.
- Suspension travel.
- Tire friction.
- Angular damping.
- Air rotation torque.
- Gravity.
- Ground contact behavior.

Tune these values through repeated gameplay testing.

Do not assume that physically realistic vehicle simulation automatically produces the correct game feel.

The target is the distinctive responsive, slightly exaggerated, fun arcade physics of Hill Climb Racing.

## PHYSICS VALIDATION

Create a test track containing:

- Flat road.
- Small bumps.
- Steep uphill.
- Steep downhill.
- Deep valley.
- Large jump.
- Uneven landing surface.

Test every vehicle on the same track.

Compare the resulting behavior with genuine Hill Climb Racing gameplay footage.

Adjust the physics until the driving experience is recognizably close to the reference while preserving each Sudanese vehicle's unique characteristics.

Do not claim physics parity without actual testing.

## Status in this project (2026-12-05)

Already implemented since Stage 1: dynamic RigidBody2D chassis + two independent wheel RigidBody2Ds, manual spring-damper suspension, RWD torque, air-control rotation, momentum/coasting, flip crash, per-vehicle config (hilux_config.gd). Still to do (folded into Stage 5 verification): a dedicated validation test track with the seven features above, the full exposed tuning set per vehicle, and a tuning pass comparing feel against Hill Climb Racing footage.
