# Unit Art Workflow

Earl requested this process for every future Riftfall unit and redesign. It follows [[Art Direction]], [[D-042 2D Cut-out Animation]] and the original [[Models and Textures#Pyre|Pyre production pack]]. See the [brief](Assets/Pyre/References/00-pyre-brief.md), [reference folder](Assets/Pyre/References/), [final sheet](Assets/Pyre/Pyre-Sheet.png) and [motion board](Assets/Pyre/Pyre-Motion.webp).

## 1. Review and draw one concept

Read the hero kit and review Pyre’s original base, all six style examples, her finished illustration and her in-game size. Use the new hero’s own reference for costume and identity. Keep the silhouette original and readable on a phone. Draw a transparent full-body idle with clear margins, roughly 2 to 2.5 heads tall, tapered warm ink, flat shadows, expressive eyes and connected hair. Check hand placement, costume continuity, pose and foot alignment.

## 2. Wait for Earl’s approval

Show that single design and log it as a draft in [[Models and Textures]]. Wait for explicit approval of this version before making poses, cutouts, effects, animation or integration. Approval of a previous design does not carry over to a redesign. Keep the approved master and earlier versions.

## 3. Draw the battle poses and cutouts

Create separate transparent illustrations for attack, ability and hit using the approved idle. Check the expressions and equipment against the master. Keep these as reference art. Build the playable character from individually drawn parts with overlap behind joints. Separate the rear hair or hood, front hair, face, torso, each arm and leg, cape or other moving cloth, held props and hand effects as applicable. Check each expression under the fringe. Include smile, blink, cast and hit portraits.

## 4. Assemble and animate

Save individual transparent PNGs, a layered PSD, neutral assembly and layout JSON. Record z-order, local and canvas pivots, parent links, face swaps and ground anchor. Use Pyre’s 1440 square rig and shared idle, attack, ability and hit motions. Adapt the movement to each silhouette. Parent props to the correct hand and move loose hair and cloth with follow-through. Animate the parts in Roblox. Whole-body pose swaps alone do not satisfy this requirement.

## 5. Preview and check

Export each motion as a 16-frame 4 by 4 sheet with 256 px cells, timing and release cues, and a transparent looping WebP. Make a labeled expression and battle pose sheet plus a combined four-motion preview. Inspect all frames for clipped edges, slipping feet, disconnected limbs and hair, wrong layer order or floating props. Check thumbnail readability beside Pyre.

## 6. Integrate and hand off

Use the live Rojo project for the rig player, packed textures, animated preview, portraits, ability icons, projectile and impact effects. Preserve combat rules unless Earl requests a change. Test Studio previews and a battle, including release timing, hit recovery, cooldowns and cleanup. Record the test scope and remaining gaps. Save the art, previews, sources, prompts, import files, build scripts, Studio captures, live paths and dated code snapshot in the shared vault and link them in [[Models and Textures]]. Give Earl the sheet, motion preview and downloadable files.
