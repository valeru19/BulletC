# Prototype goal (spec section 2)

3D arena shooter, angled top-down view (~60°), camera follows the player. One player, one gun, one arena, enemy waves. A session is 10–15 minutes: survive 3 waves to win; death restarts.

The prototype exists to test one hypothesis: is it fun to lose a round because a reload was interrupted. The whole game depth is one decision: finish the reload (a strong armor-piercing round) or interrupt it (an instant weak shot that consumes a round from reserve). Art, audio, and waves are only scaffolding around that decision.

Decision criterion for every architecture choice: what is the simplest way to test that hypothesis in 3–4 weeks of solo development?
