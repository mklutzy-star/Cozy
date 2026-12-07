package dev.cozywitch.spell;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import com.mojang.math.Transformation;
import org.joml.Matrix4f;
import org.joml.Quaternionf;
import org.joml.Vector3f;

import net.minecraft.core.BlockPos;
import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.Brightness;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.EntityTypes;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

/**
 * Grasping Hand: a big spectral amethyst hand built from block-display "bones".
 * It floats where you look, grabs a mob or a block, carries it wherever you aim,
 * and lets go (with a toss) when you cast again. Sneak to pull it closer.
 * Finger curls and growth are animated with display interpolation, so they move smoothly.
 */
public final class GraspingHand implements SpellEffects.Lingering {
	public static final String TAG = "cozywitch_hand";
	private static final Map<UUID, GraspingHand> ACTIVE = new HashMap<>();

	private static final float SCALE = 1.8F;
	private static final int LIFETIME = 20 * 30;
	private static final float CURL_OPEN = 0.2F;
	private static final float CURL_CLOSED = 1.55F;

	// x offset, length of each finger (index..pinky), in hand-local units before SCALE.
	private static final float[][] FINGERS = {{-0.225F, 0.42F}, {-0.075F, 0.48F}, {0.075F, 0.44F}, {0.225F, 0.36F}};

	private final ServerLevel level;
	private final ServerPlayer owner;
	private final List<Display.BlockDisplay> parts = new ArrayList<>();
	private Vec3 anchor;
	private float curl = CURL_OPEN;
	private int age;
	private int closingAge = -1;

	private LivingEntity heldMob;
	private BlockState carriedState;
	private Display.BlockDisplay carriedDisplay;

	private GraspingHand(ServerLevel level, ServerPlayer owner, Vec3 start) {
		this.level = level;
		this.owner = owner;
		this.anchor = start;
	}

	// ------------------------------------------------------------------
	// Entry points
	// ------------------------------------------------------------------

	static boolean summon(ServerLevel level, ServerPlayer player) {
		if (handleRecast(player)) {
			return true;
		}
		HitResult hit = player.pick(8.0, 0.0F, false);
		Vec3 start = hit.getType() == HitResult.Type.MISS ? player.getEyePosition().add(player.getLookAngle().scale(4.0)) : hit.getLocation();
		GraspingHand hand = new GraspingHand(level, player, start);
		hand.build();
		ACTIVE.put(player.getUUID(), hand);
		SpellEffects.add(hand);
		Fx.magicCircle(level, start.add(0, -0.5, 0), 1.4, Fx.LAVENDER, 0);
		Fx.burst(level, ParticleTypes.WITCH, start, 25, 0.5, 0.05);
		level.playSound(null, BlockPos.containing(start), SoundEvents.AMETHYST_BLOCK_RESONATE, SoundSource.PLAYERS, 1.0F, 0.5F);
		hand.tryGrabAtCrosshair();
		return true;
	}

	/** If the player already has a hand out, casting again grabs or lets go. */
	public static boolean handleRecast(ServerPlayer player) {
		GraspingHand hand = ACTIVE.get(player.getUUID());
		if (hand == null) {
			return false;
		}
		hand.onRecast();
		return true;
	}

	public static void releaseFor(ServerPlayer player) {
		GraspingHand hand = ACTIVE.get(player.getUUID());
		if (hand != null) {
			hand.letGo(false);
			hand.discardAll();
		}
	}

	public static void releaseAll() {
		for (GraspingHand hand : new ArrayList<>(ACTIVE.values())) {
			hand.letGo(false);
			hand.discardAll();
		}
		ACTIVE.clear();
	}

	public static boolean isHandPart(Entity entity) {
		return entity.entityTags().contains(TAG);
	}

	// ------------------------------------------------------------------
	// Building and posing the hand
	// ------------------------------------------------------------------

	private void build() {
		BlockState skin = Blocks.AMETHYST_BLOCK.defaultBlockState();
		for (int i = 0; i < 6; i++) { // palm, four fingers, thumb
			parts.add(spawnPart(i == 0 ? Blocks.STAINED_GLASS.purple().defaultBlockState() : skin));
		}
		pose(curl, 0.05F, 0);
	}

	private Display.BlockDisplay spawnPart(BlockState state) {
		Display.BlockDisplay part = EntityTypes.BLOCK_DISPLAY.create(level, EntitySpawnReason.MOB_SUMMONED);
		part.setBlockState(state);
		part.addTag(TAG);
		part.setPosRotInterpolationDuration(3);
		part.setBrightnessOverride(Brightness.FULL_BRIGHT);
		part.setGlowingTag(true);
		part.setGlowColorOverride(Fx.LAVENDER);
		part.snapTo(anchor.x, anchor.y, anchor.z, yaw(), pitch());
		level.addFreshEntity(part);
		return part;
	}

	/** Sets every bone's transform; the client blends to it over {@code duration} ticks. */
	private void pose(float curl, float grow, int duration) {
		for (int i = 0; i < parts.size(); i++) {
			Display.BlockDisplay part = parts.get(i);
			part.setTransformationInterpolationDuration(duration);
			part.setTransformationInterpolationDelay(0);
			part.setTransformation(new Transformation(boneMatrix(i, curl, grow)));
		}
	}

	private static Matrix4f boneMatrix(int bone, float curl, float grow) {
		Matrix4f m = new Matrix4f().scale(SCALE * grow);
		if (bone == 0) {
			// Palm: a flat slab behind the knuckles.
			return m.translate(-0.3F, -0.06F, -0.38F).scale(0.6F, 0.12F, 0.53F);
		}
		if (bone <= 4) {
			float[] f = FINGERS[bone - 1];
			float w = 0.12F;
			float h = 0.11F;
			return m.translate(f[0], 0.0F, 0.15F)
					.rotateX(curl)
					.translate(-w / 2, -h / 2, 0.0F)
					.scale(w, h, f[1]);
		}
		// Thumb: angled out from the side of the palm, folding in as the hand closes.
		float w = 0.13F;
		float h = 0.12F;
		return m.translate(-0.3F, 0.0F, -0.12F)
				.rotateY(-0.7F + curl * 0.45F)
				.rotateX(curl * 0.6F)
				.translate(-w / 2, -h / 2, 0.0F)
				.scale(w, h, 0.34F);
	}

	// ------------------------------------------------------------------
	// Ticking
	// ------------------------------------------------------------------

	@Override
	public boolean tick() {
		if (closingAge >= 0) {
			closingAge++;
			if (closingAge % 2 == 0) {
				Fx.burst(level, Fx.dust(Fx.LAVENDER, 1.2F), anchor, 6, 0.4, 0.0);
			}
			if (closingAge >= 12) {
				Fx.burst(level, ParticleTypes.WITCH, anchor, 20, 0.5, 0.05);
				discardAll();
				return true;
			}
			return false;
		}

		if (!owner.isAlive() || owner.isRemoved() || owner.level() != level || ++age > LIFETIME) {
			letGo(false);
			return false;
		}

		// Follow the crosshair, smoothly, with a gentle hover bob.
		double reach = owner.isShiftKeyDown() ? 2.6 : 4.2;
		Vec3 target = owner.getEyePosition().add(owner.getLookAngle().scale(reach)).add(0.0, Math.sin(age * 0.15) * 0.08, 0.0);
		anchor = anchor.lerp(target, 0.3);
		for (Display.BlockDisplay part : parts) {
			part.snapTo(anchor.x, anchor.y, anchor.z, yaw(), pitch());
		}

		// Animation: grow in, then idle finger wiggle or a firm grip.
		if (age == 2) {
			pose(curl, 1.0F, 8);
		} else if (age > 10 && age % 6 == 0 && !isHolding()) {
			curl = CURL_OPEN + 0.18F * (float) Math.sin(age * 0.12);
			pose(curl, 1.0F, 6);
		}

		Vec3 grip = gripPoint();
		if (heldMob != null) {
			if (!heldMob.isAlive() || heldMob.isRemoved() || heldMob.level() != level) {
				heldMob = null;
				openHand();
			} else {
				heldMob.setPos(grip.x, grip.y - heldMob.getBbHeight() * 0.5, grip.z);
				heldMob.setDeltaMovement(Vec3.ZERO);
				heldMob.resetFallDistance();
				heldMob.hurtMarked = true;
			}
		}
		if (carriedDisplay != null) {
			carriedDisplay.snapTo(grip.x, grip.y, grip.z, yaw(), pitch());
		}
		if (!isHolding() && age > 10) {
			// Sweep the open hand into a mob to snatch it.
			LivingEntity mob = nearestMob(new AABB(grip, grip).inflate(1.0));
			if (mob != null) {
				grabMob(mob);
			}
		}

		// Sparkles: a violet trail, and a swirl around whatever is held.
		if (age % 2 == 0) {
			Fx.at(level, ParticleTypes.WITCH, anchor.add(0, 0.2, 0));
			Fx.at(level, Fx.dust(Fx.LAVENDER, 1.0F), anchor);
		}
		if (isHolding() && age % 3 == 0) {
			double a = age * 0.4;
			Fx.at(level, ParticleTypes.ENCHANT, grip.add(Math.cos(a) * 0.6, 0.2, Math.sin(a) * 0.6));
			Fx.at(level, ParticleTypes.END_ROD, grip.add(Math.cos(a + Math.PI) * 0.6, -0.2, Math.sin(a + Math.PI) * 0.6));
		}
		return false;
	}

	// ------------------------------------------------------------------
	// Grabbing and letting go
	// ------------------------------------------------------------------

	private void onRecast() {
		if (closingAge >= 0) {
			return;
		}
		if (isHolding()) {
			letGo(true);
		} else if (!tryGrabAtCrosshair()) {
			letGo(false);
		}
	}

	private boolean tryGrabAtCrosshair() {
		Vec3 from = owner.getEyePosition();
		Vec3 to = from.add(owner.getLookAngle().scale(10.0));
		LivingEntity best = null;
		double bestDist = Double.MAX_VALUE;
		for (LivingEntity mob : level.getEntitiesOfClass(LivingEntity.class, owner.getBoundingBox().inflate(10.0), this::canGrab)) {
			var clip = mob.getBoundingBox().inflate(0.4).clip(from, to);
			if (clip.isPresent()) {
				double d = clip.get().distanceToSqr(from);
				if (d < bestDist) {
					bestDist = d;
					best = mob;
				}
			}
		}
		if (best != null) {
			anchor = best.position().add(0, best.getBbHeight() + 0.4, 0);
			grabMob(best);
			return true;
		}

		HitResult hit = owner.pick(8.0, 0.0F, false);
		if (hit.getType() == HitResult.Type.BLOCK && hit instanceof BlockHitResult blockHit) {
			BlockPos pos = blockHit.getBlockPos();
			BlockState state = level.getBlockState(pos);
			if (canLift(pos, state)) {
				level.setBlock(pos, Blocks.AIR.defaultBlockState(), 3);
				carriedState = state;
				anchor = Vec3.atCenterOf(pos).add(0, 0.8, 0);
				carriedDisplay = EntityTypes.BLOCK_DISPLAY.create(level, EntitySpawnReason.MOB_SUMMONED);
				carriedDisplay.setBlockState(state);
				carriedDisplay.addTag(TAG);
				carriedDisplay.setPosRotInterpolationDuration(3);
				carriedDisplay.setTransformation(new Transformation(new Matrix4f().translate(-0.4F, -0.4F, -0.4F).scale(0.8F)));
				carriedDisplay.snapTo(anchor.x, anchor.y, anchor.z, yaw(), pitch());
				level.addFreshEntity(carriedDisplay);
				Fx.burst(level, ParticleTypes.CLOUD, Vec3.atCenterOf(pos), 10, 0.4, 0.02);
				closeHand();
				return true;
			}
		}
		return false;
	}

	private void grabMob(LivingEntity mob) {
		heldMob = mob;
		Fx.burst(level, ParticleTypes.WITCH, mob.position().add(0, mob.getBbHeight() * 0.5, 0), 20, 0.4, 0.05);
		closeHand();
	}

	private void closeHand() {
		curl = CURL_CLOSED;
		pose(curl, 1.0F, 4);
		level.playSound(null, BlockPos.containing(anchor), SoundEvents.AMETHYST_CLUSTER_PLACE, SoundSource.PLAYERS, 1.0F, 0.7F);
	}

	private void openHand() {
		curl = CURL_OPEN;
		pose(curl, 1.0F, 4);
	}

	/** Drops or tosses whatever is held, then folds the hand away. */
	private void letGo(boolean toss) {
		if (closingAge >= 0) {
			return;
		}
		Vec3 grip = gripPoint();
		Vec3 look = owner.getLookAngle();
		if (heldMob != null) {
			if (toss) {
				heldMob.setDeltaMovement(look.x * 1.1, look.y * 0.8 + 0.3, look.z * 1.1);
				heldMob.hurtMarked = true;
			}
			heldMob = null;
		}
		if (carriedState != null) {
			BlockPos pos = BlockPos.containing(grip);
			if (level.getBlockState(pos).canBeReplaced()) {
				level.setBlock(pos, carriedState, 3);
			} else {
				Block.dropResources(carriedState, level, pos);
			}
			Fx.burst(level, ParticleTypes.CLOUD, Vec3.atCenterOf(pos), 8, 0.4, 0.02);
			carriedState = null;
		}
		if (carriedDisplay != null) {
			carriedDisplay.discard();
			carriedDisplay = null;
		}
		if (toss) {
			Fx.burst(level, ParticleTypes.SWEEP_ATTACK, grip, 1, 0.0, 0.0);
			level.playSound(null, BlockPos.containing(grip), SoundEvents.PHANTOM_FLAP, SoundSource.PLAYERS, 1.0F, 1.2F);
		}
		ACTIVE.remove(owner.getUUID(), this);
		closingAge = 0;
		curl = 0.0F;
		pose(curl, 0.02F, 10);
	}

	private void discardAll() {
		for (Display.BlockDisplay part : parts) {
			part.discard();
		}
		parts.clear();
		if (carriedDisplay != null) {
			carriedDisplay.discard();
			carriedDisplay = null;
		}
		ACTIVE.remove(owner.getUUID(), this);
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

	private boolean isHolding() {
		return heldMob != null || carriedState != null;
	}

	private boolean canGrab(LivingEntity mob) {
		return mob != owner && mob.isAlive() && !(mob instanceof Player) && mob.getBbHeight() < 4.0F;
	}

	private LivingEntity nearestMob(AABB box) {
		LivingEntity best = null;
		double bestDist = Double.MAX_VALUE;
		for (LivingEntity mob : level.getEntitiesOfClass(LivingEntity.class, box, this::canGrab)) {
			double d = mob.distanceToSqr(box.getCenter());
			if (d < bestDist) {
				bestDist = d;
				best = mob;
			}
		}
		return best;
	}

	private boolean canLift(BlockPos pos, BlockState state) {
		if (state.isAir() || state.hasBlockEntity() || !state.getFluidState().isEmpty()) {
			return false;
		}
		if (state.hasProperty(BlockStateProperties.DOUBLE_BLOCK_HALF) || state.hasProperty(BlockStateProperties.BED_PART)) {
			return false;
		}
		float hardness = state.getDestroySpeed(level, pos);
		return hardness >= 0.0F && hardness < 30.0F;
	}

	/** Where held things sit: just under the curled fingers. */
	private Vec3 gripPoint() {
		Vector3f local = new Vector3f(0.0F, -0.42F * SCALE, 0.25F * SCALE);
		new Quaternionf().rotateY((float) Math.toRadians(-yaw())).rotateX((float) Math.toRadians(pitch())).transform(local);
		return anchor.add(local.x, local.y, local.z);
	}

	private float yaw() {
		return owner.getYRot();
	}

	private float pitch() {
		return Mth.clamp(owner.getXRot() * 0.6F, -30.0F, 50.0F);
	}
}
