package dev.cozywitch.spell;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

/** Runs spells that last for more than one tick (rain clouds, fire walls...). */
public final class SpellEffects {
	/** A lingering spell. Return {@code true} from {@link #tick()} once it has finished. */
	public interface Lingering {
		boolean tick();
	}

	private static final List<Lingering> ACTIVE = new ArrayList<>();

	private SpellEffects() {
	}

	public static void add(Lingering effect) {
		ACTIVE.add(effect);
	}

	public static void tick() {
		if (ACTIVE.isEmpty()) {
			return;
		}
		// Copy so a spell can safely start another spell while ticking.
		List<Lingering> snapshot = new ArrayList<>(ACTIVE);
		ACTIVE.clear();
		for (Iterator<Lingering> it = snapshot.iterator(); it.hasNext(); ) {
			Lingering effect = it.next();
			boolean done;
			try {
				done = effect.tick();
			} catch (RuntimeException e) {
				dev.cozywitch.CozyWitch.LOGGER.error("A spell fizzled", e);
				done = true;
			}
			if (!done) {
				ACTIVE.add(effect);
			}
		}
	}
}
