package dev.cozywitch.spell;

import net.minecraft.core.particles.DustParticleOptions;
import net.minecraft.core.particles.ParticleOptions;
import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.phys.Vec3;

/** Small particle-drawing helpers shared by every spell. */
public final class Fx {
	public static final int LAVENDER = 0xB58CFF;
	public static final int VIOLET = 0x8A3FFC;
	public static final int RAIN_BLUE = 0x5EC8FF;
	public static final int EMBER = 0xFF7A1A;
	public static final int LEAF = 0x6EE06A;
	public static final int WIND = 0xE8F4FF;
	public static final int FEATHER = 0xFFF2C8;
	public static final int MOON = 0xD9C2FF;

	private Fx() {
	}

	public static DustParticleOptions dust(int rgb, float scale) {
		return new DustParticleOptions(rgb, scale);
	}

	public static void at(ServerLevel level, ParticleOptions particle, Vec3 pos) {
		level.sendParticles(particle, pos.x, pos.y, pos.z, 1, 0.0, 0.0, 0.0, 0.0);
	}

	public static void burst(ServerLevel level, ParticleOptions particle, Vec3 pos, int count, double spread, double speed) {
		level.sendParticles(particle, pos.x, pos.y, pos.z, count, spread, spread, spread, speed);
	}

	/** A flat ring of particles around {@code center}, rotated by {@code phase} radians. */
	public static void ring(ServerLevel level, ParticleOptions particle, Vec3 center, double radius, int points, double phase) {
		for (int i = 0; i < points; i++) {
			double a = phase + Math.PI * 2.0 * i / points;
			at(level, particle, center.add(Math.cos(a) * radius, 0.0, Math.sin(a) * radius));
		}
	}

	/**
	 * One frame of a witch's magic circle: an outer ring, a counter-rotating inner ring,
	 * a spinning star of rune lines, and glyphs drifting up from the edge.
	 */
	public static void magicCircle(ServerLevel level, Vec3 center, double radius, int color, double phase) {
		DustParticleOptions main = dust(color, 1.1F);
		DustParticleOptions soft = dust(blend(color, 0xFFFFFF, 0.45F), 0.8F);
		Vec3 c = center.add(0.0, 0.05, 0.0);
		int outer = Math.max(16, (int) (radius * 10));
		ring(level, main, c, radius, outer, phase);
		ring(level, soft, c, radius * 0.62, Math.max(10, outer / 2), -phase * 1.6);

		// Five-pointed star connecting points on the inner ring.
		for (int i = 0; i < 5; i++) {
			double a1 = phase * 0.7 + Math.PI * 2.0 * i / 5.0;
			double a2 = phase * 0.7 + Math.PI * 2.0 * ((i + 2) % 5) / 5.0;
			Vec3 p1 = c.add(Math.cos(a1) * radius * 0.92, 0.0, Math.sin(a1) * radius * 0.92);
			Vec3 p2 = c.add(Math.cos(a2) * radius * 0.92, 0.0, Math.sin(a2) * radius * 0.92);
			line(level, soft, p1, p2, Math.max(4, (int) (radius * 3)));
		}

		for (int i = 0; i < 3; i++) {
			double a = phase * 2.0 + i * 2.1;
			level.sendParticles(ParticleTypes.ENCHANT, c.x + Math.cos(a) * radius, c.y + 0.3, c.z + Math.sin(a) * radius, 1, 0.0, 0.4, 0.0, 0.0);
		}
	}

	public static void line(ServerLevel level, ParticleOptions particle, Vec3 from, Vec3 to, int points) {
		for (int i = 0; i <= points; i++) {
			at(level, particle, from.lerp(to, i / (double) points));
		}
	}

	/** A rising helix around {@code center}; {@code t} goes 0..1 over the animation. */
	public static void helix(ServerLevel level, ParticleOptions particle, Vec3 center, double radius, double height, double t, int strands) {
		for (int s = 0; s < strands; s++) {
			double a = t * Math.PI * 6.0 + s * Math.PI * 2.0 / strands;
			at(level, particle, center.add(Math.cos(a) * radius, t * height, Math.sin(a) * radius));
		}
	}

	public static int blend(int a, int b, float t) {
		int r = (int) (((a >> 16) & 0xFF) * (1 - t) + ((b >> 16) & 0xFF) * t);
		int g = (int) (((a >> 8) & 0xFF) * (1 - t) + ((b >> 8) & 0xFF) * t);
		int bl = (int) ((a & 0xFF) * (1 - t) + (b & 0xFF) * t);
		return (r << 16) | (g << 8) | bl;
	}
}
