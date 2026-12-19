// Fighter._ground_impulse. Use the scalar/vector precision of GDScript at
// each operation, including the assignment of each component of anchor_v.
#include "voxel_core.h"
#include "engine_math.h"

#include <algorithm>
#include <cmath>
#include <limits>

using namespace godot;
using namespace vc;

namespace {
struct WalkKeys {
	Variant swing = String("swing");
	Variant anchor = String("anchor");
	Variant slip = String("slip");
	StringName center_i = StringName("center_i");
};
} // namespace

Vector3 VoxelCore::ground_impulse(Object *fighter, RigidBody3D *shin_l, RigidBody3D *shin_r, const Variant &ft_l, const Variant &ft_r,
		const Vector3 &t_pos, const Quaternion &yaw_q, const Vector3 &move_local, const Vector3 &world_dir, const Vector3 &lv, const Vector3 &v_smooth,
		double speed, double push, double size, double dt, double mass, double stand_f, double accel_mod, double heavy, double hop,
		double brake, bool limit_stride, int kick_stand, bool player, bool center_ok, double center_i, const PackedFloat64Array &rules) const {
	if (rules.size() < 8 || fighter == nullptr) {
		return Vector3();
	}
	// As in leg_plant, these keys live as long as the engine's string table.
	static const WalkKeys *keys = new WalkKeys;
	const double *k = rules.ptr();
	const double V = k[0], ANCHOR_K = k[1], STANCE_K = k[2], CENTER_K = k[3];
	const double CENTER_NEAR = k[4], CENTER_KI = k[5], CENTER_LEAK = k[6], CENTER_MAX = k[7];
	const double dir_f = (move_local.z < 0 ? 1.0 + 0.35 * move_local.z : 1.0) * (1.0 - 0.15 * std::abs(move_local.x));
	Vector3 move_world = world_dir * (real_t)speed * (real_t)dir_f * (real_t)push;
	const Vector3 sole(0, (real_t)(-4.0 * V * size), 0);
	RigidBody3D *shins[] = { shin_l, shin_r }; // Null if severed.
	const Variant *feet[] = { &ft_l, &ft_r };
	Vector3 foot[2], anchor[2], anchor_v;
	bool planted[2] = {};
	int count = 0;
	for (int i = 0; i < 2; ++i) {
		if (!shins[i]) {
			continue;
		}
		// The stride limit also considers feet that have left the ground.
		if (limit_stride) {
			foot[i] = shins[i]->get_global_transform().xform(sole);
		}
		if (feet[i]->get_type() != Variant::DICTIONARY) {
			continue;
		}
		Dictionary ft = *feet[i];
		if ((bool)ft[keys->swing]) {
			continue;
		}
		if (!limit_stride) {
			foot[i] = shins[i]->get_global_transform().xform(sole);
		}
		anchor[i] = ft[keys->anchor];
		const double dx = (double)anchor[i].x - foot[i].x;
		const double dz = (double)anchor[i].z - foot[i].z;
		ft[keys->slip] = (double)Vector2((real_t)dx, (real_t)dz).length();
		anchor_v.x = (real_t)(anchor_v.x + dx * ANCHOR_K);
		anchor_v.z = (real_t)(anchor_v.z + dz * ANCHOR_K);
		planted[i] = true;
		++count;
	}
	if (count > 0) {
		move_world += clamp_len(anchor_v / (real_t)count, 1.5);
		const Vector3 side = yaw_q.xform(Vector3(1, 0, 0));
		const bool moving = move_local.length_squared() > 0.01;
		auto offset = [&](const Vector3 &p) { return Vector3(p.x - t_pos.x, 0, p.z - t_pos.z); };
		if (count == 1 && moving) {
			const Vector3 off = offset(anchor[planted[0] ? 0 : 1]);
			move_world += clamp_len(side * off.dot(side) * (real_t)0.6 * (real_t)STANCE_K, 0.25);
		}
		if (kick_stand >= 0 && kick_stand < 2 && planted[kick_stand]) {
			const Vector3 off = offset(anchor[kick_stand]);
			move_world += clamp_len(side * off.dot(side) * (real_t)STANCE_K, 0.2);
		}
		if (count == 2) {
			Vector3 off = offset((anchor[0] + anchor[1]) * (real_t)0.5);
			if (moving) {
				off = side * off.dot(side);
			}
			if (player) {
				const double off_x = off.dot(side);
				const double asked = move_local.length() * speed * dir_f;
				if (center_ok && std::abs(off_x) < CENTER_NEAR && std::abs(side.dot(lv)) < 0.1 &&
						!(asked > 0.5 && Vector2(v_smooth.x, v_smooth.z).length() < 0.4 * asked)) {
					center_i = std::clamp((center_i + off_x * (CENTER_KI * dt)) * std::exp(-CENTER_LEAK * dt), -CENTER_MAX, CENTER_MAX);
				} else {
					center_i *= std::exp(-3.0 * dt);
				}
				fighter->set(keys->center_i, center_i);
				off += side * (real_t)center_i;
			}
			move_world += clamp_len(off * (real_t)CENTER_K, 1.0);
		}
	}

	if (limit_stride && move_world.length_squared() > 0.01) {
		const Vector3 dir = eng_normalized(Vector3(move_world.x, 0, move_world.z));
		const double none = -std::numeric_limits<double>::infinity();
		double front = none;
		for (int i = 0; i < 2; ++i) {
			if (shins[i]) {
				front = gd_maxf(front, (foot[i] - t_pos).dot(dir));
			}
		}
		if (front > none && front < -0.45 * size) {
			const double hold = std::clamp((-front - 0.45 * size) / (0.25 * size), 0.0, 1.0);
			move_world -= dir * move_world.dot(dir) * (real_t)hold;
		}
	}
	const double accel = (2.5 + 18.5 * std::min(1, count)) * stand_f * accel_mod * (0.55 + 0.45 * heavy) * hop;
	Vector2 change = Vector2(move_world.x - lv.x, move_world.z - lv.z).limit_length(6);
	if (brake < 1.0) {
		const Vector2 forward = Vector2(lv.x, lv.z).normalized();
		change -= forward * (real_t)gd_minf(0.0, change.dot(forward)) * (real_t)(1.0 - brake);
	}
	const Vector2 impulse = change * (real_t)accel * (real_t)mass * (real_t)dt;
	return Vector3(impulse.x, 0, impulse.y);
}
