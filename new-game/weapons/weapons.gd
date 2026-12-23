class_name Weapons
extends RefCounted
## What each weapon can do: how it is carried and held on guard, the blows of its string,
## and the one that is charged up. The poses are explained in FightPose. A pose says only
## what changes from the one before it, and the first one what changes from being on guard.
##
## A blow goes `go` metres forward between `go_from` and `go_to`, hits from `hits_from` to
## `hits_to` or shoots at `shoots`, and the next one can begin at `next`. All in seconds.
## `slams` is when it comes down on the ground, and `hop` how fast it takes them up.
##
## Of the weapon itself, `blade` is from where to where along it something can be hit, and
## `push` how hard, in kg m/s. `stops` is how many seconds all stands still when it hits, and
## `fills` how many it takes to charge. A `shot` begins at `from`, and its tip is `tip`
## ahead of the middle of its model.

const ALL := {
	"sword": {
		blade = Vector2(0.07, 0.9), push = 5.0, stops = 0.05, fills = 0.6,
		carry = {at = Vector3(0.23, 0.78, -0.1), aim = Vector4(0, -14, -28, 0)},
		guard = {at = Vector3(0.17, 1.03, -0.36), aim = Vector4(0, 14, 48, 0), body = Vector4(32, 2, 0, 0.09),
			right = Vector3(0.07, -0.27, 0), left = Vector3(-0.07, 0.24, 55), off = Vector3(-0.19, 0.84, 0.05), elbows = Vector2(0, 0.7)},
		string = [
			{name = "cut", go = 0.45, go_from = 0.1, go_to = 0.26, hits_from = 0.14, hits_to = 0.3, next = 0.3, poses = [
				{at_time = 0.0},
				{at_time = 0.13, at = Vector3(0.36, 1.3, 0.0), aim = Vector4(38, -120, 5, 90), body = Vector4(-30, -3, 2, 0.08), off = Vector3(-0.22, 1.0, -0.2)},
				{at_time = 0.2, at = Vector3(0.14, 1.14, -0.43), aim = Vector4(38, -8, 0, 90), body = Vector4(12, 6, 0, 0.12)},
				{at_time = 0.26, at = Vector3(-0.14, 0.93, -0.33), aim = Vector4(38, 92, 0, 90), body = Vector4(42, 10, 0, 0.13), off = Vector3(-0.22, 0.86, 0.1)},
				{at_time = 0.44, at = Vector3(-0.2, 0.88, -0.18), aim = Vector4(34, 138, 0, 90), body = Vector4(52, 9, 0, 0.12)},
			]},
			{name = "back cut", go = 0.4, go_from = 0.06, go_to = 0.22, hits_from = 0.1, hits_to = 0.26, next = 0.28, poses = [
				{at_time = 0.0, at = Vector3(-0.22, 0.9, -0.14), aim = Vector4(30, 140, 0, -20), body = Vector4(52, 6, 0, 0.12), off = Vector3(-0.24, 0.86, 0.1)},
				{at_time = 0.09, at = Vector3(-0.24, 0.94, -0.12), aim = Vector4(30, 148, 0, -90), body = Vector4(54, 4, -2, 0.12)},
				{at_time = 0.17, at = Vector3(0.05, 1.1, -0.45), aim = Vector4(30, 12, 0, -90), body = Vector4(12, 4, 0, 0.11)},
				{at_time = 0.23, at = Vector3(0.34, 1.27, -0.24), aim = Vector4(30, -88, 0, -90), body = Vector4(-22, -2, 2, 0.09)},
				{at_time = 0.42, at = Vector3(0.38, 1.33, -0.05), aim = Vector4(30, -128, 6, -90), body = Vector4(-32, -3, 2, 0.08), off = Vector3(-0.22, 0.95, -0.15)},
			]},
			{name = "falling cut", go = 0.75, go_from = 0.14, go_to = 0.32, hits_from = 0.19, hits_to = 0.36, next = 0.5, poses = [
				{at_time = 0.0, at = Vector3(0.28, 1.4, 0.02), aim = Vector4(-8, -20, 140, 0), body = Vector4(-22, -4, 2, 0.07), off = Vector3(-0.2, 1.05, -0.3)},
				{at_time = 0.16, at = Vector3(0.2, 1.52, -0.02), aim = Vector4(-6, 0, 172, 0), body = Vector4(-14, -9, 0, 0.05), still = true},
				{at_time = 0.24, at = Vector3(0.12, 1.34, -0.42), aim = Vector4(-4, 0, 62, 0), body = Vector4(10, 8, 0, 0.12), right = Vector3(0.07, -0.42, 0), left = Vector3(-0.08, 0.36, 50)},
				{at_time = 0.3, at = Vector3(0.05, 0.98, -0.5), aim = Vector4(-2, 0, -4, 0), body = Vector4(18, 20, 0, 0.19), off = Vector3(-0.28, 0.95, 0.2)},
				{at_time = 0.37, at = Vector3(0.02, 0.82, -0.4), aim = Vector4(0, 2, -34, 0), body = Vector4(22, 24, 0, 0.21)},
				{at_time = 0.66, at = Vector3(0.04, 0.84, -0.38), aim = Vector4(0, 4, -28, 0), body = Vector4(22, 18, 0, 0.18)},
			]},
		],
		ready = {at = Vector3(0.24, 1.06, 0.03), aim = Vector4(0, 2, 3, 50), body = Vector4(-46, -2, 2, 0.17), right = Vector3(0.07, -0.24, 0), left = Vector3(-0.08, 0.36, 60), off = Vector3(-0.1, 1.12, -0.42)},
		charge = {name = "lunge", go = 1.8, go_from = 0.05, go_to = 0.24, hits_from = 0.07, hits_to = 0.36, next = 0.62, thrust = true, poses = [
			{at_time = 0.0},
			{at_time = 0.06, at = Vector3(0.25, 1.06, 0.07), body = Vector4(-50, -3, 2, 0.18)},
			{at_time = 0.17, at = Vector3(0.05, 1.07, -0.62), aim = Vector4(0, 0, 2, 80), body = Vector4(48, 15, 0, 0.22), right = Vector3(0.05, -0.54, 0), left = Vector3(-0.08, 0.44, 60), off = Vector3(-0.3, 0.96, 0.3)},
			{at_time = 0.4, at = Vector3(0.05, 1.06, -0.63), still = true},
			{at_time = 0.8, at = Vector3(0.15, 1.04, -0.42), aim = Vector4(0, 10, 36, 20), body = Vector4(34, 6, 0, 0.12), right = Vector3(0.07, -0.3, 0), left = Vector3(-0.07, 0.26, 55), off = Vector3(-0.2, 0.86, 0.08)},
		]},
	},
	"claymore": {
		blade = Vector2(0.08, 1.15), push = 16.0, stops = 0.09, fills = 0.95,
		carry = {at = Vector3(0.18, 0.98, -0.22), aim = Vector4(-14, 0, 124, 90)},
		guard = {at = Vector3(0.06, 1.0, -0.3), aim = Vector4(0, 6, 54, 0), both = 1.0, on = Vector3(0, -0.15, 0), body = Vector4(-18, 5, 0, 0.1),
			right = Vector3(0.11, 0.2, -35), left = Vector3(-0.09, -0.24, 5)},
		string = [
			{name = "falling blow", go = 0.6, go_from = 0.2, go_to = 0.42, hits_from = 0.27, hits_to = 0.49, next = 0.54, poses = [
				{at_time = 0.0},
				{at_time = 0.25, at = Vector3(0.22, 1.34, 0.0), aim = Vector4(42, -125, 8, 90), body = Vector4(-48, -5, 4, 0.08)},
				{at_time = 0.37, at = Vector3(0.12, 1.12, -0.42), aim = Vector4(42, -12, 0, 90), body = Vector4(0, 10, 0, 0.14), right = Vector3(0.1, -0.3, 0), left = Vector3(-0.1, 0.2, 40)},
				{at_time = 0.45, at = Vector3(-0.16, 0.86, -0.32), aim = Vector4(42, 82, -4, 90), body = Vector4(38, 17, -2, 0.18)},
				{at_time = 0.76, at = Vector3(-0.22, 0.82, -0.16), aim = Vector4(36, 126, 0, 90), body = Vector4(54, 13, -2, 0.16)},
			]},
			{name = "sweep", go = 0.6, go_from = 0.16, go_to = 0.38, hits_from = 0.24, hits_to = 0.48, next = 0.54, poses = [
				{at_time = 0.0, at = Vector3(-0.2, 0.96, -0.18), aim = Vector4(-4, 128, 0, -60), body = Vector4(54, 6, 0, 0.14), right = Vector3(0.1, -0.3, 0), left = Vector3(-0.1, 0.2, 40)},
				{at_time = 0.19, at = Vector3(-0.2, 1.02, -0.14), aim = Vector4(-4, 146, 2, -90), body = Vector4(62, 2, 0, 0.12)},
				{at_time = 0.34, at = Vector3(0.06, 1.0, -0.45), aim = Vector4(-4, 12, 0, -90), body = Vector4(8, 8, 0, 0.16), right = Vector3(0.11, 0.2, -40), left = Vector3(-0.1, -0.3, 5)},
				{at_time = 0.44, at = Vector3(0.28, 1.0, -0.24), aim = Vector4(-4, -86, 0, -90), body = Vector4(-38, 6, 0, 0.16)},
				{at_time = 0.76, at = Vector3(0.3, 1.04, -0.05), aim = Vector4(-4, -126, 4, -90), body = Vector4(-55, 1, 0, 0.12)},
			]},
			{name = "cleave", go = 0.8, go_from = 0.26, go_to = 0.48, hits_from = 0.33, hits_to = 0.56, next = 0.86, slams = 0.52, poses = [
				{at_time = 0.0, at = Vector3(0.2, 1.3, 0.0), aim = Vector4(-6, -20, 135, 0), body = Vector4(-22, -4, 0, 0.07)},
				{at_time = 0.27, at = Vector3(0.05, 1.5, -0.01), aim = Vector4(-3, 0, 164, 0), body = Vector4(-8, -12, 0, 0.04), still = true},
				{at_time = 0.4, at = Vector3(0.05, 1.38, -0.4), aim = Vector4(0, 0, 64, 0), body = Vector4(4, 8, 0, 0.13), right = Vector3(0.1, -0.36, 0), left = Vector3(-0.1, 0.32, 40)},
				{at_time = 0.47, at = Vector3(0.03, 0.96, -0.52), aim = Vector4(0, 0, -6, 0), body = Vector4(8, 26, 0, 0.22)},
				{at_time = 0.52, at = Vector3(0.02, 0.76, -0.44), aim = Vector4(0, 0, -38, 0), body = Vector4(8, 32, 0, 0.27)},
				{at_time = 0.82, still = true},
				{at_time = 1.15, at = Vector3(0.04, 0.9, -0.36), aim = Vector4(0, 2, 10, 0), body = Vector4(0, 14, 0, 0.16)},
			]},
		],
		ready = {at = Vector3(0.24, 1.04, -0.02), aim = Vector4(-8, -140, 0, 90), body = Vector4(-62, 2, 4, 0.16), right = Vector3(0.17, 0.14, -60), left = Vector3(-0.15, -0.18, -10)},
		charge = {name = "whirl", go = 1.2, go_from = 0.1, go_to = 0.5, hits_from = 0.12, hits_to = 0.62, next = 0.9, poses = [
			{at_time = 0.0},
			{at_time = 0.09, spin = -14.0, body = Vector4(-66, 1, 4, 0.17)},
			{at_time = 0.2, at = Vector3(0.16, 1.05, -0.38), aim = Vector4(-4, -58, 0, 90), body = Vector4(-22, 5, 0, 0.16), spin = 50.0, right = Vector3(0.15, -0.1, -10), left = Vector3(-0.15, 0.1, 20)},
			{at_time = 0.34, at = Vector3(0.05, 1.05, -0.45), aim = Vector4(-2, 0, 0, 90), body = Vector4(8, 8, 0, 0.17), spin = 210.0},
			{at_time = 0.47, at = Vector3(-0.02, 1.04, -0.45), aim = Vector4(0, 28, 0, 90), body = Vector4(20, 8, 0, 0.17), spin = 335.0},
			{at_time = 0.6, at = Vector3(-0.12, 0.98, -0.34), aim = Vector4(4, 80, 0, 90), body = Vector4(38, 10, 0, 0.17), spin = 364.0},
			{at_time = 1.05, at = Vector3(-0.2, 0.94, -0.18), aim = Vector4(8, 122, 0, 90), body = Vector4(52, 6, 0, 0.14), spin = 360.0},
		]},
	},
	"mace": {
		blade = Vector2(0.3, 0.51), push = 13.0, stops = 0.09, fills = 0.8,
		carry = {at = Vector3(0.25, 0.77, -0.05), aim = Vector4(0, -8, -46, 0)},
		guard = {at = Vector3(0.27, 1.08, -0.2), aim = Vector4(-8, 0, 76, 0), body = Vector4(-14, 5, 0, 0.1), right = Vector3(0.12, 0.18, -35), left = Vector3(-0.1, -0.2, 5), off = Vector3(-0.15, 1.02, -0.32), on = Vector3(0, -0.07, 0)},
		string = [
			{name = "blow", go = 0.5, go_from = 0.16, go_to = 0.36, hits_from = 0.21, hits_to = 0.41, next = 0.46, poses = [
				{at_time = 0.0},
				{at_time = 0.2, at = Vector3(0.34, 1.34, 0.06), aim = Vector4(35, -100, 32, 90), body = Vector4(-45, -5, 4, 0.08), off = Vector3(-0.18, 1.08, -0.4)},
				{at_time = 0.31, at = Vector3(0.14, 1.12, -0.44), aim = Vector4(35, -6, 8, 90), body = Vector4(8, 10, 0, 0.14), right = Vector3(0.1, -0.26, 0), left = Vector3(-0.1, 0.2, 40)},
				{at_time = 0.38, at = Vector3(-0.14, 0.88, -0.32), aim = Vector4(35, 74, 0, 90), body = Vector4(38, 17, -2, 0.18), off = Vector3(-0.28, 0.9, 0.12)},
				{at_time = 0.64, at = Vector3(-0.2, 0.84, -0.16), aim = Vector4(32, 110, 0, 90), body = Vector4(50, 14, -2, 0.16)},
			]},
			{name = "back blow", go = 0.45, go_from = 0.12, go_to = 0.32, hits_from = 0.18, hits_to = 0.38, next = 0.44, poses = [
				{at_time = 0.0, at = Vector3(-0.22, 0.86, -0.12), aim = Vector4(32, 120, 0, -40), body = Vector4(54, 9, -2, 0.15), off = Vector3(-0.28, 0.92, 0.12), right = Vector3(0.1, -0.26, 0), left = Vector3(-0.1, 0.2, 40)},
				{at_time = 0.16, at = Vector3(-0.24, 0.84, -0.09), aim = Vector4(32, 138, -4, -90), body = Vector4(60, 8, -2, 0.16)},
				{at_time = 0.28, at = Vector3(0.05, 1.08, -0.45), aim = Vector4(32, 10, 0, -90), body = Vector4(10, 6, 0, 0.12)},
				{at_time = 0.35, at = Vector3(0.33, 1.33, -0.2), aim = Vector4(32, -70, 8, -90), body = Vector4(-28, -3, 3, 0.08)},
				{at_time = 0.6, at = Vector3(0.35, 1.42, -0.04), aim = Vector4(30, -104, 20, -90), body = Vector4(-40, -7, 4, 0.07), off = Vector3(-0.18, 1.05, -0.3)},
			]},
			{name = "smash", go = 0.65, go_from = 0.24, go_to = 0.44, hits_from = 0.3, hits_to = 0.5, next = 0.74, poses = [
				{at_time = 0.0, at = Vector3(0.26, 1.42, 0.0), aim = Vector4(0, -10, 130, 0), body = Vector4(-24, -5, 0, 0.06), off = Vector3(0.0, 1.3, -0.25)},
				{at_time = 0.24, at = Vector3(0.1, 1.54, 0.02), aim = Vector4(0, 0, 164, 0), body = Vector4(-6, -13, 0, 0.03), both = 1.0, still = true},
				{at_time = 0.36, at = Vector3(0.05, 1.32, -0.44), aim = Vector4(0, 0, 58, 0), body = Vector4(4, 12, 0, 0.14), right = Vector3(0.1, -0.34, 0), left = Vector3(-0.1, 0.3, 40)},
				{at_time = 0.42, at = Vector3(0.03, 0.88, -0.5), aim = Vector4(0, 0, -12, 0), body = Vector4(6, 28, 0, 0.23)},
				{at_time = 0.47, at = Vector3(0.02, 0.7, -0.44), aim = Vector4(0, 0, -44, 0), body = Vector4(6, 34, 0, 0.28)},
				{at_time = 0.7, still = true},
				{at_time = 1.0, at = Vector3(0.1, 0.86, -0.36), aim = Vector4(0, 0, 10, 0), body = Vector4(-4, 16, 0, 0.17)},
			]},
		],
		ready = {at = Vector3(0.2, 1.44, 0.05), aim = Vector4(-14, -12, 150, 0), both = 1.0, body = Vector4(-34, -9, 3, 0.12), right = Vector3(0.13, 0.24, -40), left = Vector3(-0.1, -0.22, 5)},
		charge = {name = "slam", go = 1.1, go_from = 0.1, go_to = 0.32, hits_from = 0.2, hits_to = 0.38, next = 0.95, slams = 0.36, hop = 2.2, poses = [
			{at_time = 0.0},
			{at_time = 0.15, at = Vector3(0.04, 1.54, 0.04), aim = Vector4(0, 0, 174, 0), body = Vector4(-6, -14, 0, 0.0), still = true},
			{at_time = 0.27, at = Vector3(0.05, 1.32, -0.44), aim = Vector4(0, 0, 66, 0), body = Vector4(4, 12, 0, 0.1), right = Vector3(0.1, -0.34, 0), left = Vector3(-0.1, 0.32, 40)},
			{at_time = 0.33, at = Vector3(0.03, 0.8, -0.52), aim = Vector4(0, 0, -16, 0), body = Vector4(6, 34, 0, 0.28)},
			{at_time = 0.37, at = Vector3(0.02, 0.46, -0.5), aim = Vector4(0, 0, -50, 0), body = Vector4(6, 50, 0, 0.37)},
			{at_time = 0.8, still = true},
			{at_time = 1.2, at = Vector3(0.14, 0.86, -0.34), aim = Vector4(0, 0, 14, 0), body = Vector4(-6, 16, 0, 0.17)},
		]},
	},
	"dagger": {
		blade = Vector2(0.06, 0.286), push = 1.5, stops = 0.03, fills = 0.45,
		flips = true,
		carry = {at = Vector3(0.23, 0.79, -0.1), aim = Vector4(0, -6, -35, 0)},
		guard = {at = Vector3(0.18, 1.06, -0.3), aim = Vector4(0, 20, 26, 0), body = Vector4(-8, 12, 0, 0.14), right = Vector3(0.12, 0.1, -25), left = Vector3(-0.1, -0.2, 0), off = Vector3(-0.13, 1.02, -0.3), elbows = Vector2(0.15, 0.15)},
		string = [
			{name = "slash", go = 0.35, go_from = 0.05, go_to = 0.18, hits_from = 0.08, hits_to = 0.21, next = 0.21, poses = [
				{at_time = 0.0},
				{at_time = 0.08, at = Vector3(0.36, 1.2, -0.06), aim = Vector4(12, -95, 0, 90), body = Vector4(-30, 8, 0, 0.13)},
				{at_time = 0.14, at = Vector3(0.1, 1.16, -0.46), aim = Vector4(12, 0, 0, 90), body = Vector4(14, 12, 0, 0.15)},
				{at_time = 0.19, at = Vector3(-0.18, 1.06, -0.3), aim = Vector4(12, 92, 0, 90), body = Vector4(38, 12, 0, 0.15), off = Vector3(-0.24, 0.96, -0.02)},
				{at_time = 0.32, at = Vector3(-0.22, 1.04, -0.2), aim = Vector4(10, 120, 0, 90), body = Vector4(45, 10, 0, 0.14)},
			]},
			{name = "back slash", go = 0.3, go_from = 0.04, go_to = 0.16, hits_from = 0.06, hits_to = 0.19, next = 0.2, poses = [
				{at_time = 0.0, at = Vector3(-0.23, 1.1, -0.18), aim = Vector4(-14, 126, 0, -40), body = Vector4(46, 10, 0, 0.14), off = Vector3(-0.24, 0.96, 0.0)},
				{at_time = 0.06, at = Vector3(-0.24, 1.14, -0.17), aim = Vector4(-14, 136, 0, -90)},
				{at_time = 0.12, at = Vector3(0.06, 1.08, -0.46), aim = Vector4(-14, 5, 0, -90), body = Vector4(6, 12, 0, 0.15)},
				{at_time = 0.17, at = Vector3(0.33, 0.99, -0.2), aim = Vector4(-14, -90, 0, -90), body = Vector4(-26, 10, 0, 0.15), off = Vector3(-0.14, 1.04, -0.3)},
				{at_time = 0.3, at = Vector3(0.34, 0.99, -0.08), aim = Vector4(-12, -118, 0, -90), body = Vector4(-34, 10, 0, 0.14)},
			]},
			{name = "stab", go = 0.7, go_from = 0.06, go_to = 0.17, hits_from = 0.07, hits_to = 0.24, next = 0.28, thrust = true, poses = [
				{at_time = 0.0, at = Vector3(0.3, 1.02, 0.03), aim = Vector4(0, 0, 4, 40), body = Vector4(-42, 8, 0, 0.16), off = Vector3(-0.12, 1.06, -0.36)},
				{at_time = 0.07, at = Vector3(0.29, 1.02, 0.07), body = Vector4(-48, 7, 0, 0.17)},
				{at_time = 0.15, at = Vector3(0.06, 1.14, -0.6), aim = Vector4(0, 0, 4, 85), body = Vector4(46, 18, 0, 0.21), right = Vector3(0.08, -0.4, 0), left = Vector3(-0.08, 0.34, 45), off = Vector3(-0.3, 0.98, 0.18)},
				{at_time = 0.24, still = true},
				{at_time = 0.42, at = Vector3(0.13, 1.08, -0.42), aim = Vector4(0, 8, 16, 40), body = Vector4(20, 12, 0, 0.15)},
			]},
			{name = "rising cut", go = 0.4, go_from = 0.1, go_to = 0.24, hits_from = 0.12, hits_to = 0.27, next = 0.42, hop = 1.3, poses = [
				{at_time = 0.0, at = Vector3(0.24, 0.78, -0.02), aim = Vector4(0, 0, -30, 180), body = Vector4(-28, 22, 4, 0.26), right = Vector3(0.12, -0.16, -10), left = Vector3(-0.1, 0.16, 20), off = Vector3(-0.2, 1.0, -0.2)},
				{at_time = 0.1, at = Vector3(0.25, 0.7, 0.02), aim = Vector4(0, 0, -52, 180), body = Vector4(-34, 27, 4, 0.31), still = true},
				{at_time = 0.18, at = Vector3(0.12, 1.08, -0.5), aim = Vector4(0, 4, 28, 180), body = Vector4(16, 3, 0, 0.1)},
				{at_time = 0.24, at = Vector3(0.05, 1.5, -0.34), aim = Vector4(0, 8, 92, 180), body = Vector4(34, -9, -2, 0.0), off = Vector3(-0.3, 0.86, 0.12)},
				{at_time = 0.5, at = Vector3(0.05, 1.54, -0.22), aim = Vector4(0, 10, 116, 180), body = Vector4(38, -8, -2, 0.03)},
			]},
		],
		ready = {works = Vector3(1, 0, 0), at = Vector3(0.24, 1.28, -0.03), aim = Vector4(0, 6, -22, 180), body = Vector4(-34, 14, 2, 0.23), right = Vector3(0.12, 0.26, -40), left = Vector3(-0.1, -0.2, 5), off = Vector3(-0.1, 1.0, -0.4)},
		charge = {name = "pounce", go = 2.0, go_from = 0.04, go_to = 0.36, hits_from = 0.2, hits_to = 0.44, next = 0.66, hop = 3.4, poses = [
			{at_time = 0.0},
			{at_time = 0.05, at = Vector3(0.24, 1.26, -0.03), body = Vector4(-36, 16, 2, 0.26)},
			{at_time = 0.22, at = Vector3(0.22, 1.5, -0.06), aim = Vector4(0, 4, -16, 180), body = Vector4(-30, -4, 2, 0.02), still = true},
			{at_time = 0.32, at = Vector3(0.08, 1.12, -0.52), aim = Vector4(0, 0, -60, 180), body = Vector4(26, 24, 0, 0.12), right = Vector3(0.1, -0.36, 0), left = Vector3(-0.1, 0.32, 40)},
			{at_time = 0.39, at = Vector3(0.05, 0.78, -0.52), aim = Vector4(0, 0, -76, 180), body = Vector4(34, 40, 0, 0.32), off = Vector3(-0.32, 0.9, 0.1)},
			{at_time = 0.62, still = true},
			{at_time = 0.95, works = Vector3.ZERO, at = Vector3(0.16, 1.0, -0.36), aim = Vector4(0, 16, 10, 90), body = Vector4(4, 14, 0, 0.17)},
		]},
	},
	"spear": {
		blade = Vector2(1.2, 1.735), push = 8.0, stops = 0.05, fills = 0.6,
		carry = {at = Vector3(0.25, 0.79, -0.03), by = Vector3(0, 0.45, 0), aim = Vector4(0, -4, 32, 0)},
		guard = {at = Vector3(0.2, 0.92, 0.08), aim = Vector4(0, 7, 6, 0), both = 1.0, on = Vector3(0, 0.5, 0), body = Vector4(-42, 6, 0, 0.11), right = Vector3(0.12, 0.26, -50), left = Vector3(-0.1, -0.26, 5), elbows = Vector2(0.3, 0)},
		string = [
			{name = "thrust", go = 0.45, go_from = 0.09, go_to = 0.23, hits_from = 0.12, hits_to = 0.28, next = 0.36, thrust = true, poses = [
				{at_time = 0.0},
				{at_time = 0.12, at = Vector3(0.24, 0.96, 0.2), on = Vector3(0, 0.56, 0), aim = Vector4(0, 6, 4, 0), body = Vector4(-56, 1, 2, 0.12)},
				{at_time = 0.21, at = Vector3(0.12, 1.02, -0.26), aim = Vector4(0, 5, 3, 0), on = Vector3(0, 0.2, 0), body = Vector4(-14, 15, 0, 0.17), left = Vector3(-0.09, -0.42, 5), right = Vector3(0.1, 0.3, -45)},
				{at_time = 0.28, still = true},
				{at_time = 0.5, at = Vector3(0.19, 0.95, 0.0), on = Vector3(0, 0.45, 0), aim = Vector4(0, 6, 5, 0), body = Vector4(-36, 7, 0, 0.12)},
			]},
			{name = "long thrust", go = 0.9, go_from = 0.08, go_to = 0.24, hits_from = 0.1, hits_to = 0.32, next = 0.42, thrust = true, poses = [
				{at_time = 0.0, at = Vector3(0.24, 0.98, 0.16), on = Vector3(0, 0.54, 0), aim = Vector4(0, 6, 4, 0), body = Vector4(-54, 2, 2, 0.12)},
				{at_time = 0.1, at = Vector3(0.24, 0.99, 0.2), on = Vector3(0, 0.56, 0), body = Vector4(-58, 0, 2, 0.13)},
				{at_time = 0.21, at = Vector3(0.06, 1.04, -0.42), aim = Vector4(0, 3, 2, 0), on = Vector3(0, 0.09, 0), body = Vector4(2, 23, 0, 0.21), right = Vector3(0.1, -0.4, 0), left = Vector3(-0.1, 0.34, 45)},
				{at_time = 0.32, still = true},
				{at_time = 0.58, at = Vector3(0.16, 1.0, -0.14), aim = Vector4(0, 5, 4, 0), on = Vector3(0, 0.36, 0), body = Vector4(-16, 8, 0, 0.14)},
			]},
			{name = "sweep", blade = Vector2(0.6, 1.73), go = 0.4, go_from = 0.16, go_to = 0.36, hits_from = 0.22, hits_to = 0.44, next = 0.62, poses = [
				{at_time = 0.0, at = Vector3(0.18, 1.02, -0.14), on = Vector3(0, 0.14, 0), aim = Vector4(6, -60, 2, 90), body = Vector4(-48, 2, 2, 0.12), right = Vector3(0.14, 0.18, -50), left = Vector3(-0.13, -0.2, 0)},
				{at_time = 0.19, at = Vector3(0.15, 1.05, -0.09), aim = Vector4(8, -108, 4, 90), body = Vector4(-64, 0, 3, 0.12)},
				{at_time = 0.32, at = Vector3(0.1, 1.02, -0.33), aim = Vector4(8, -10, 0, 90), body = Vector4(0, 10, 0, 0.15)},
				{at_time = 0.41, at = Vector3(-0.07, 0.97, -0.32), aim = Vector4(8, 78, 0, 90), body = Vector4(34, 10, 0, 0.17)},
				{at_time = 0.74, at = Vector3(-0.12, 0.95, -0.2), aim = Vector4(8, 112, 0, 90), body = Vector4(50, 6, 0, 0.15)},
			]},
		],
		ready = {at = Vector3(0.24, 1.0, 0.26), on = Vector3(0, 0.6, 0), aim = Vector4(0, 5, 3, 0), body = Vector4(-64, -2, 4, 0.18), right = Vector3(0.13, 0.36, -60), left = Vector3(-0.1, -0.24, 5)},
		charge = {name = "drive", go = 2.4, go_from = 0.04, go_to = 0.26, hits_from = 0.06, hits_to = 0.44, next = 0.72, thrust = true, poses = [
			{at_time = 0.0},
			{at_time = 0.06, at = Vector3(0.24, 1.0, 0.29), body = Vector4(-68, -3, 4, 0.19)},
			{at_time = 0.12, at = Vector3(0.16, 1.04, -0.16), on = Vector3(0, 0.26, 0), both = 0.7, body = Vector4(-14, 12, 0, 0.2), right = Vector3(0.08, -0.5, 0), left = Vector3(-0.08, 0.44, 50)},
			{at_time = 0.19, at = Vector3(0.05, 1.03, -0.63), aim = Vector4(0, 1, 1, 0), both = 0.0, on = Vector3(0, 0.1, 0), body = Vector4(50, 19, 0, 0.23), off = Vector3(-0.34, 0.92, 0.22)},
			{at_time = 0.44, still = true},
			{at_time = 0.95, at = Vector3(0.18, 0.98, -0.04), both = 1.0, on = Vector3(0, 0.44, 0), aim = Vector4(0, 6, 5, 0), body = Vector4(-28, 8, 0, 0.13), right = Vector3(0.11, 0.1, -40), left = Vector3(-0.1, -0.2, 5)},
		]},
	},
	"bow": {
		lefty = true, fills = 0.75,
		shot = {model = "arrow", speed = 52.0, push = 1.5, from = Vector3(-0.017, 0.068, -0.3), tip = 0.41},
		carry = {at = Vector3(-0.25, 0.78, -0.06), aim = Vector4(0, 8, 16, 0)},
		# There is an arrow on the string, and the right hand is on it.
		guard = {at = Vector3(-0.04, 0.98, -0.42), aim = Vector4(-24, 0, 84, 0), both = 1.0, works = Vector3(0, 1, 0), body = Vector4(-52, 3, 0, 0.07),
			left = Vector3(-0.07, -0.2, -15), right = Vector3(0.09, 0.2, -70), off = Vector3(0.21, 0.86, 0.1), elbows = Vector2(0.1, 0.4)},
		string = [
			{name = "quick shot", shoots = 0.2, strength = 0.75, next = 0.62, poses = [
				{at_time = 0.0},
				{at_time = 0.17, at = Vector3(0.08, 1.2, -0.55), aim = Vector4(-14, 0, 90, 0), works = Vector3(0.7, 1, 0), body = Vector4(-72, -1, 0, 0.05), off = Vector3(0.13, 1.28, 0.02), elbows = Vector2(0.3, 1), still = true},
				{at_time = 0.2},
				{at_time = 0.215, works = Vector3.ZERO, both = 0.0},
				{at_time = 0.32, at = Vector3(0.05, 1.18, -0.55), aim = Vector4(-20, 4, 86, 0), off = Vector3(0.2, 1.22, 0.14)},
				{at_time = 0.46, at = Vector3(-0.02, 1.02, -0.45), aim = Vector4(-26, 0, 82, 0), off = Vector3(0.22, 0.88, 0.1), body = Vector4(-46, 4, 0, 0.07), elbows = Vector2(0.1, 0.4)},
				{at_time = 0.5, works = Vector3(0, 1, 0)},
				{at_time = 0.66, both = 1.0, at = Vector3(-0.04, 0.99, -0.42)},
			]},
			{name = "quick shot, low", go = 0.35, go_from = 0.02, go_to = 0.18, shoots = 0.22, strength = 0.75, next = 0.64, poses = [
				{at_time = 0.0},
				{at_time = 0.19, at = Vector3(0.08, 1.06, -0.55), aim = Vector4(-30, 0, 90, 0), works = Vector3(0.74, 1, 0), body = Vector4(-70, 2, 0, 0.19), off = Vector3(0.14, 1.12, 0.04), elbows = Vector2(0.3, 1), left = Vector3(-0.09, -0.32, -10), right = Vector3(0.1, 0.28, -70), still = true},
				{at_time = 0.22},
				{at_time = 0.235, works = Vector3.ZERO, both = 0.0},
				{at_time = 0.34, at = Vector3(0.05, 1.04, -0.55), aim = Vector4(-34, 4, 86, 0), off = Vector3(0.21, 1.08, 0.15)},
				{at_time = 0.48, at = Vector3(-0.02, 0.98, -0.45), aim = Vector4(-28, 0, 82, 0), off = Vector3(0.22, 0.86, 0.1), body = Vector4(-46, 4, 0, 0.11), elbows = Vector2(0.1, 0.4)},
				{at_time = 0.52, works = Vector3(0, 1, 0)},
				{at_time = 0.68, both = 1.0, at = Vector3(-0.04, 0.99, -0.42), body = Vector4(-50, 3, 0, 0.08), left = Vector3(-0.07, -0.2, -15), right = Vector3(0.09, 0.2, -70)},
			]},
			{name = "strong shot", shoots = 0.4, strength = 1.0, next = 0.86, poses = [
				{at_time = 0.0},
				{at_time = 0.12, at = Vector3(0.02, 1.02, -0.5), aim = Vector4(-20, 0, 86, 0), works = Vector3(0.2, 1, 0), body = Vector4(-64, 1, 0, 0.08)},
				{at_time = 0.33, at = Vector3(0.09, 1.22, -0.58), aim = Vector4(-8, 0, 91, 0), works = Vector3(1, 1, 0), body = Vector4(-80, -4, 0, 0.06), off = Vector3(0.13, 1.3, 0.05), elbows = Vector2(0.35, 1), left = Vector3(-0.08, -0.26, -15), right = Vector3(0.1, 0.26, -75), still = true},
				{at_time = 0.4},
				{at_time = 0.415, works = Vector3.ZERO, both = 0.0},
				{at_time = 0.56, at = Vector3(0.07, 1.22, -0.58), aim = Vector4(-20, 6, 84, 0), off = Vector3(0.2, 1.26, 0.2)},
				{at_time = 0.72, at = Vector3(-0.02, 1.02, -0.45), aim = Vector4(-26, 0, 82, 0), off = Vector3(0.22, 0.88, 0.1), body = Vector4(-46, 4, 0, 0.07), elbows = Vector2(0.1, 0.4)},
				{at_time = 0.76, works = Vector3(0, 1, 0)},
				{at_time = 0.92, both = 1.0, at = Vector3(-0.04, 0.99, -0.42), left = Vector3(-0.07, -0.2, -15), right = Vector3(0.09, 0.2, -70)},
			]},
		],
		ready = {at = Vector3(0.09, 1.21, -0.58), aim = Vector4(-6, 0, 90, 0), works = Vector3(1, 1, 0), body = Vector4(-80, -3, 0, 0.08), off = Vector3(0.13, 1.29, 0.05), elbows = Vector2(0.35, 1), left = Vector3(-0.09, -0.28, -15), right = Vector3(0.11, 0.28, -75)},
		charge = {name = "full draw", shoots = 0.03, strength = 1.6, next = 0.5, poses = [
			{at_time = 0.0},
			{at_time = 0.03},
			{at_time = 0.045, works = Vector3.ZERO, both = 0.0},
			{at_time = 0.2, at = Vector3(0.07, 1.2, -0.58), aim = Vector4(-22, 6, 82, 0), off = Vector3(0.19, 1.27, 0.22), still = true},
			{at_time = 0.38, at = Vector3(-0.01, 1.04, -0.47), aim = Vector4(-26, 0, 82, 0), off = Vector3(0.22, 0.88, 0.1), body = Vector4(-46, 4, 0, 0.07), elbows = Vector2(0.1, 0.4)},
			{at_time = 0.42, works = Vector3(0, 1, 0)},
			{at_time = 0.58, both = 1.0, at = Vector3(-0.04, 0.98, -0.42), left = Vector3(-0.07, -0.2, -15), right = Vector3(0.09, 0.2, -70)},
		]},
	},
	"crossbow": {
		lefty = true, fills = 0.5,
		shot = {model = "bolt", speed = 62.0, push = 2.0, from = Vector3(0, 0.04, -0.45), tip = 0.142},
		# The left hand is under the front of the stock, and the right one behind the trigger.
		grasps = [Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)), Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))],
		carry = {at = Vector3(-0.06, 0.92, -0.33), by = Vector3(0, -0.008, -0.2), aim = Vector4(0, 36, 62, 0), both = 1.0, works = Vector3(1, 0, 0)},
		guard = {at = Vector3(0.07, 1.06, -0.43), by = Vector3(0, -0.008, -0.2), aim = Vector4(0, 5, 82, 0), both = 1.0, works = Vector3(1, 0, 0), body = Vector4(-32, 4, 0, 0.08),
			right = Vector3(0.11, 0.2, -45), left = Vector3(-0.09, -0.2, 0), elbows = Vector2(0, 0.35)},
		string = [
			{name = "shot from the shoulder", shoots = 0.16, strength = 1.0, next = 0.66, poses = [
				{at_time = 0.0},
				{at_time = 0.14, at = Vector3(0.11, 1.26, -0.45), aim = Vector4(0, 0, 90, 0), body = Vector4(-40, 4, 0, 0.06), elbows = Vector2(0, 0.7), still = true},
				{at_time = 0.16},
				{at_time = 0.175, works = Vector3.ZERO},
				{at_time = 0.21, at = Vector3(0.11, 1.28, -0.41), aim = Vector4(0, 0, 96, 0), body = Vector4(-43, 0, 0, 0.06)},
				{at_time = 0.35, at = Vector3(0.04, 1.03, -0.36), aim = Vector4(0, 16, 68, 0), body = Vector4(-22, 10, 0, 0.11), works = Vector3(0, 0, 1), elbows = Vector2(0, 0.1)},
				{at_time = 0.46, works = Vector3(0, 1, 1)},
				{at_time = 0.6, at = Vector3(0.05, 1.0, -0.37), aim = Vector4(0, 16, 74, 0), works = Vector3(1, 0, 1), body = Vector4(-26, 11, 0, 0.12)},
				{at_time = 0.74, at = Vector3(0.07, 1.06, -0.43), aim = Vector4(0, 6, 82, 0), works = Vector3(1, 0, 0), body = Vector4(-32, 5, 0, 0.08), elbows = Vector2(0, 0.35)},
			]},
			{name = "shot from the hip", go = 0.35, go_from = 0.0, go_to = 0.14, shoots = 0.13, strength = 1.0, next = 0.62, poses = [
				{at_time = 0.0},
				{at_time = 0.11, at = Vector3(0.13, 1.0, -0.42), aim = Vector4(0, 0, 91, 10), body = Vector4(-38, 0, 0, 0.14), left = Vector3(-0.1, -0.28, 0), right = Vector3(0.12, 0.26, -50), still = true},
				{at_time = 0.13},
				{at_time = 0.145, works = Vector3.ZERO},
				{at_time = 0.18, at = Vector3(0.14, 1.01, -0.36), aim = Vector4(0, 0, 97, 10), body = Vector4(-42, -4, 0, 0.13)},
				{at_time = 0.31, at = Vector3(0.04, 1.01, -0.36), aim = Vector4(0, 16, 68, 0), body = Vector4(-22, 10, 0, 0.12), works = Vector3(0, 0, 1), elbows = Vector2(0, 0.1)},
				{at_time = 0.42, works = Vector3(0, 1, 1)},
				{at_time = 0.56, at = Vector3(0.05, 0.98, -0.37), aim = Vector4(0, 16, 74, 0), works = Vector3(1, 0, 1), body = Vector4(-26, 11, 0, 0.13)},
				{at_time = 0.7, at = Vector3(0.07, 1.06, -0.43), aim = Vector4(0, 6, 82, 0), works = Vector3(1, 0, 0), body = Vector4(-32, 5, 0, 0.08), elbows = Vector2(0, 0.35), left = Vector3(-0.09, -0.2, 0), right = Vector3(0.11, 0.2, -45)},
			]},
			{name = "kneeling shot", shoots = 0.32, strength = 1.25, next = 0.9, poses = [
				{at_time = 0.0},
				{at_time = 0.28, at = Vector3(0.11, 0.93, -0.46), aim = Vector4(0, 0, 90, 0), body = Vector4(-40, 5, 0, 0.38), left = Vector3(-0.1, -0.26, 5), right = Vector3(0.12, 0.3, -12), elbows = Vector2(0, 0.7), still = true},
				{at_time = 0.32},
				{at_time = 0.335, works = Vector3.ZERO},
				{at_time = 0.38, at = Vector3(0.11, 0.95, -0.42), aim = Vector4(0, 0, 96, 0), body = Vector4(-43, 1, 0, 0.38)},
				{at_time = 0.54, at = Vector3(0.04, 0.76, -0.36), aim = Vector4(0, 16, 68, 0), body = Vector4(-22, 10, 0, 0.37), works = Vector3(0, 0, 1), elbows = Vector2(0, 0.1)},
				{at_time = 0.66, works = Vector3(0, 1, 1)},
				{at_time = 0.82, at = Vector3(0.05, 0.85, -0.39), aim = Vector4(0, 16, 76, 0), works = Vector3(1, 0, 1), body = Vector4(-26, 11, 0, 0.3)},
				{at_time = 1.02, at = Vector3(0.07, 1.06, -0.43), aim = Vector4(0, 6, 82, 0), works = Vector3(1, 0, 0), body = Vector4(-32, 5, 0, 0.08), elbows = Vector2(0, 0.35), left = Vector3(-0.09, -0.2, 0), right = Vector3(0.11, 0.2, -45)},
			]},
		],
		ready = {at = Vector3(0.11, 1.25, -0.46), aim = Vector4(0, 0, 90, 0), body = Vector4(-42, 6, 0, 0.1), elbows = Vector2(0, 0.7), right = Vector3(0.12, 0.26, -50), left = Vector3(-0.1, -0.26, 0)},
		charge = {name = "aimed shot", shoots = 0.02, strength = 1.8, next = 0.6, poses = [
			{at_time = 0.0},
			{at_time = 0.02},
			{at_time = 0.035, works = Vector3.ZERO},
			{at_time = 0.08, at = Vector3(0.11, 1.29, -0.38), aim = Vector4(0, 0, 100, 0), body = Vector4(-47, -3, 0, 0.09)},
			{at_time = 0.26, at = Vector3(0.04, 1.03, -0.36), aim = Vector4(0, 16, 68, 0), body = Vector4(-22, 10, 0, 0.11), works = Vector3(0, 0, 1), elbows = Vector2(0, 0.1)},
			{at_time = 0.38, works = Vector3(0, 1, 1)},
			{at_time = 0.53, at = Vector3(0.05, 1.0, -0.37), aim = Vector4(0, 16, 74, 0), works = Vector3(1, 0, 1), body = Vector4(-26, 11, 0, 0.12)},
			{at_time = 0.68, at = Vector3(0.07, 1.06, -0.43), aim = Vector4(0, 6, 82, 0), works = Vector3(1, 0, 0), body = Vector4(-32, 5, 0, 0.08), elbows = Vector2(0, 0.35), left = Vector3(-0.09, -0.2, 0), right = Vector3(0.11, 0.2, -45)},
		]},
	},
	"gun": {
		fills = 0.5,
		shot = {speed = 170.0, push = 3.4, from = Vector3(0, 0.075, -0.2)},
		grasps = [Basis(Vector3(1, 0, 0), Vector3(0, 0.94, -0.342), Vector3(0, 0.342, 0.94)), Basis(Vector3(1, 0, 0), Vector3(0, 0.94, -0.342), Vector3(0, 0.342, 0.94))],
		carry = {at = Vector3(0.24, 0.78, -0.06), aim = Vector4(0, -4, 22, 0)},
		guard = {at = Vector3(0.15, 1.06, -0.41), aim = Vector4(0, 6, 80, 0), body = Vector4(34, 2, 0, 0.06), right = Vector3(0.06, -0.2, 0), left = Vector3(-0.08, 0.18, 50), off = Vector3(-0.2, 0.84, 0.06), on = Vector3(-0.014, -0.03, -0.006), elbows = Vector2(0, 0.6)},
		string = [
			{name = "shot", shoots = 0.1, strength = 1.0, next = 0.27, poses = [
				{at_time = 0.0},
				{at_time = 0.085, at = Vector3(0.09, 1.21, -0.56), aim = Vector4(0, 0, 90, 0), body = Vector4(52, 2, 0, 0.05), works = Vector3(1, 0, 0), still = true},
				{at_time = 0.1},
				{at_time = 0.112, works = Vector3.ZERO},
				{at_time = 0.15, at = Vector3(0.1, 1.31, -0.48), aim = Vector4(0, 2, 122, 0), body = Vector4(46, -5, 0, 0.05), works = Vector3(0, 0, 0.5)},
				{at_time = 0.3, at = Vector3(0.1, 1.2, -0.54), aim = Vector4(0, 1, 92, 0), body = Vector4(50, 1, 0, 0.05), works = Vector3(0, 0, 1)},
				{at_time = 0.6, at = Vector3(0.14, 1.1, -0.44), aim = Vector4(0, 5, 84, 0), body = Vector4(38, 2, 0, 0.06)},
			]},
			{name = "low shot", go = 0.3, go_from = 0.0, go_to = 0.12, shoots = 0.12, strength = 1.0, next = 0.3, poses = [
				{at_time = 0.0},
				{at_time = 0.105, at = Vector3(0.18, 1.02, -0.48), aim = Vector4(-16, 0, 90, 0), body = Vector4(36, 6, 3, 0.15), works = Vector3(1, 0, 0), right = Vector3(0.09, -0.3, 0), left = Vector3(-0.1, 0.28, 50), still = true},
				{at_time = 0.12},
				{at_time = 0.132, works = Vector3.ZERO},
				{at_time = 0.17, at = Vector3(0.21, 1.12, -0.4), aim = Vector4(-22, -4, 122, 0), body = Vector4(29, -2, 3, 0.14), works = Vector3(0, 0, 0.5)},
				{at_time = 0.33, at = Vector3(0.17, 1.05, -0.47), aim = Vector4(-8, 0, 92, 0), body = Vector4(36, 4, 1, 0.12), works = Vector3(0, 0, 1)},
				{at_time = 0.62, at = Vector3(0.15, 1.07, -0.42), aim = Vector4(0, 5, 82, 0), body = Vector4(34, 2, 0, 0.07), right = Vector3(0.06, -0.2, 0), left = Vector3(-0.08, 0.18, 50)},
			]},
			{name = "two-handed shot", shoots = 0.2, strength = 1.4, next = 0.52, poses = [
				{at_time = 0.0, off = Vector3(-0.1, 1.0, -0.3)},
				{at_time = 0.17, at = Vector3(0.03, 1.17, -0.47), aim = Vector4(0, 0, 90, 0), body = Vector4(2, 7, 0, 0.12), both = 1.0, works = Vector3(1, 0, 0), right = Vector3(0.14, 0.06, -25), left = Vector3(-0.13, -0.1, 10), elbows = Vector2(0.2, 0.2), still = true},
				{at_time = 0.2},
				{at_time = 0.212, works = Vector3.ZERO},
				{at_time = 0.26, at = Vector3(0.03, 1.31, -0.38), aim = Vector4(0, 0, 128, 0), body = Vector4(0, -5, 0, 0.1), works = Vector3(0, 0, 0.5)},
				{at_time = 0.46, at = Vector3(0.04, 1.2, -0.48), aim = Vector4(0, 1, 94, 0), body = Vector4(2, 3, 0, 0.11), works = Vector3(0, 0, 1)},
				{at_time = 0.66, at = Vector3(0.08, 1.12, -0.44), both = 0.5, body = Vector4(18, 2, 0, 0.08), off = Vector3(-0.18, 0.92, -0.1)},
				{at_time = 0.9, at = Vector3(0.15, 1.07, -0.41), aim = Vector4(0, 6, 80, 0), body = Vector4(34, 2, 0, 0.06), both = 0.0, off = Vector3(-0.2, 0.84, 0.06), right = Vector3(0.06, -0.2, 0), left = Vector3(-0.08, 0.18, 50)},
			]},
		],
		ready = {at = Vector3(0.03, 1.2, -0.47), aim = Vector4(0, 0, 90, 0), body = Vector4(4, 8, 0, 0.1), both = 1.0, works = Vector3(1, 0, 0), right = Vector3(0.14, 0.08, -25), left = Vector3(-0.13, -0.12, 10), elbows = Vector2(0.2, 0.2)},
		charge = {name = "aimed shot", shoots = 0.02, strength = 2.2, next = 0.45, poses = [
			{at_time = 0.0},
			{at_time = 0.02},
			{at_time = 0.032, works = Vector3.ZERO},
			{at_time = 0.09, at = Vector3(0.03, 1.36, -0.35), aim = Vector4(0, 0, 136, 0), body = Vector4(0, -8, 0, 0.09), works = Vector3(0, 0, 0.5)},
			{at_time = 0.34, at = Vector3(0.04, 1.22, -0.48), aim = Vector4(0, 1, 94, 0), body = Vector4(3, 4, 0, 0.1), works = Vector3(0, 0, 1)},
			{at_time = 0.55, at = Vector3(0.08, 1.12, -0.44), both = 0.5, body = Vector4(18, 2, 0, 0.08), off = Vector3(-0.18, 0.92, -0.1)},
			{at_time = 0.8, at = Vector3(0.15, 1.07, -0.41), aim = Vector4(0, 6, 80, 0), body = Vector4(34, 2, 0, 0.06), both = 0.0, off = Vector3(-0.2, 0.84, 0.06), right = Vector3(0.06, -0.2, 0), left = Vector3(-0.08, 0.18, 50)},
		]},
		# It breaks open, throws out all six cases, and takes six new ones.
		reload = {name = "loading", ejects = 0.3, next = 1.3, poses = [
			{at_time = 0.0, off = Vector3(-0.08, 1.05, -0.36)},
			{at_time = 0.18, at = Vector3(0.07, 1.1, -0.34), aim = Vector4(0, 24, 100, 0), both = 1.0, on = Vector3(-0.03, 0.06, -0.12), body = Vector4(10, 8, 0, 0.06), elbows = Vector2.ZERO},
			{at_time = 0.3, aim = Vector4(0, 24, 132, 0), works = Vector3(0, 1, 0), on = Vector3(-0.03, -0.03, -0.11)},
			{at_time = 0.46, both = 0.0, off = Vector3(-0.19, 0.86, -0.04), aim = Vector4(0, 24, 70, 0)},
			{at_time = 0.6, still = true},
			{at_time = 0.8, both = 1.0, on = Vector3(-0.03, 0.09, 0.0), still = true},
			{at_time = 0.96, on = Vector3(-0.03, 0.08, -0.01), still = true},
			{at_time = 1.08, at = Vector3(0.1, 1.12, -0.36), aim = Vector4(0, 20, 60, 0), both = 0.3, off = Vector3(-0.16, 0.95, -0.2)},
			{at_time = 1.17, at = Vector3(0.12, 1.17, -0.38), aim = Vector4(0, 10, 118, 0), works = Vector3.ZERO, both = 0.0},
			{at_time = 1.4, at = Vector3(0.15, 1.06, -0.41), aim = Vector4(0, 6, 80, 0), body = Vector4(34, 2, 0, 0.06), off = Vector3(-0.2, 0.84, 0.06), elbows = Vector2(0, 0.6)},
		]},
	},
}


## Whether a thing is one of them.
static func has(id: String) -> bool:
	return ALL.has(id)


## Whether it sends something off, instead of hitting by itself.
static func shoots(id: String) -> bool:
	return (ALL[id] as Dictionary).has("shot")


## How a weapon is held before a move says anything about it.
static func resting(id: String) -> FightPose:
	return FightPose.new().read(ALL[id].guard as Dictionary)


## How it is held while a blow is being charged up.
static func readied(id: String) -> FightPose:
	return resting(id).read(ALL[id].ready as Dictionary)
