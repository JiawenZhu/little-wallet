#!/bin/zsh
# Art for the Aquarium and Night Market themes, drawn by Codex, 6 at a time, a few minutes each.
# Usage: design/themes.sh [name ...]   Then cut out the sprites with design/cutout.py.
cd "${0:A:h}"
mkdir -p out/themes logs

SPRITE="Realistic, beautifully lit 3D render with crisp fine detail, exact side profile facing right, body level and \
straight, fins spread, whole subject visible with nothing cropped, centred and filling about 85% of the width of a \
1536x1024 image. Soft light from above. Background: one perfectly flat, uniform pure magenta (#FF00FF) everywhere, \
no gradient, no shadow, no water, no bubbles. Nothing in the subject is magenta, pink or purple. One subject only. No text."
BACK="Portrait 1024x1536 image, used behind an app's cards, so the middle must stay calm and simple. No text, no logos, no people, no user interface."

typeset -A P
P[aqua-day]="Looking straight into a spotless, crystal-clear public aquarium tank by day. The water is extremely clear and luminous: pale aqua near the top deepening gently to clean turquoise-blue lower down, soft sunbeams slanting from above. Only the bottom fifth has pale rippled sand, a few smooth stones, small colourful corals and a little green seagrass at the left and right edges. No fish, no animals, no water surface line, no glass frame, no bubbles. Realistic, serene, premium. $BACK"
P[aqua-night]="Looking straight into a spotless, crystal-clear public aquarium tank at night. Very clear deep blue water: midnight navy at the edges, a soft teal-blue glow from above in the centre, faint moonlit beams. Only the bottom fifth has dark sand, smooth stones and small corals with a gentle bioluminescent teal and warm orange glow at the left and right edges. No fish, no animals, no water surface line, no glass frame, no bubbles. Realistic, serene, premium. $BACK"
P[market-night]="A cosy Asian night market street just after sunset, seen at eye level down the middle of the lane. The upper two thirds are open, calm dusk sky, deep plum-blue with a faint warm haze low down, and nothing hanging in it. The bottom third has small wooden food stalls with striped cloth awnings on the left and right, glowing amber from inside, light steam rising, and warm reflections on wet stone paving in the centre. Painterly realistic 3D render, soft focus, rich and inviting. No people, no lanterns, no signs, no writing. $BACK"
P[fish-clown]="A clownfish: vivid orange with three clean white bands edged in black. $SPRITE"
P[fish-tang]="A regal blue tang: royal blue body, black palette marking, bright yellow tail. $SPRITE"
P[fish-yellow]="A yellow tang: bright lemon-yellow disc-shaped body with a small white tail spine. $SPRITE"
P[fish-idol]="A Moorish idol: white, black and yellow vertical bands and one long trailing white dorsal streamer. $SPRITE"
P[fish-tetra]="A neon tetra: slim small fish with a glowing electric-blue stripe and a red lower back half, silver belly. $SPRITE"
P[fish-turtle]="A young green sea turtle swimming, front flippers mid-stroke, olive and honey patterned shell. $SPRITE"
P[lantern]="One round traditional paper lantern hanging straight down, seen exactly from the front: pure white rice paper over fine bamboo ribs, lit softly from inside, dark brass cap and base, a short hook on top and a simple cream silk tassel below. Realistic, crisp 3D render. The whole lantern with its tassel is visible, centred, filling about 88% of the height of a 1024x1536 image. The paper is plain neutral white so it can be tinted. Background: one perfectly flat, uniform pure magenta (#FF00FF) everywhere, no gradient, no glow and no shadow on the background. Nothing in the subject is magenta or pink. No writing."

names=("$@")
(( $#names )) || names=(${(k)P})
running=0
for name in $names; do
  prompt="Use your image generation tool to create this image, then save the final PNG to out/themes/$name.png in \
the current directory (overwrite it if it exists). Do not write any code or other files. ${P[$name]}"
  codex exec --skip-git-repo-check -s workspace-write -C "$PWD" -- "$prompt" < /dev/null > logs/$name.log 2>&1 &
  (( ++running % 6 == 0 )) && wait
done
wait
for name in $names; do [[ -f out/themes/$name.png ]] && echo "done  $name" || echo "MISSING $name"; done
