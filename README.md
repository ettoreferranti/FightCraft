# FightCraft

A third-person medieval brawler where you craft your own gear, then fight with it
in a castle courtyard you can climb, hide in and smash up. A Christmas holiday project.

## Play

You need [Godot 4.8](https://godotengine.org/download) (free).

- **Mac:** double-click `play.command` (expects Godot in Applications).
- **Linux / Windows:** open the folder in Godot and press Play, or run `godot --path .`

Choose **Play here** for split screen. Each player presses their join button (or its picture), then Enter (or
**Start**) begins. If you are alone, a computer fighter joins you.

**Names:** click the name under your fighter in the lobby and type your own (Enter finishes). It is remembered for
each keyboard or controller, and the host can also rename the computer fighters. They bring
silly names of their own, which tell how strong they are: *Little Noodle* is easy, *Sir Burpsalot* normal,
*Baron von Stink* hard and *Waffle of Doom* legendary. In the fight, names float over the
others in the colour of their team. Enemies who sneak or hide behind a wall do not show theirs.
A bar below a teammate's name shows their health.

**Teams:** choose *Each alone* or *Teams* next to Start. People start on the same side and computer
fighters fill up both. Press the team's name under a fighter
to change it (up to four teams). Weapons, shots, shoves and crates do not hurt your own team, arrows on
the screen show where your friends are, and the last team standing wins the round, including those who fell.

**Big arena:** more than twice the ground, for up to 8 fighters. It is chosen by itself when a fifth joins.
At most four people can share one computer.

- **iPad:** sign in to Xcode with an Apple ID, plug in the iPad, trust the Mac and turn on
  Developer Mode, then run `tools/ipad.sh`. With a free Apple ID, repeat every 7 days.
  After the first time it also works over Wi-Fi, without the cable.

### Controls

| | Keyboard + mouse | Arrow keys | Controller (Xbox names) |
|---|---|---|---|
| Menus: move | WASD | Arrows | Left stick or D-pad |
| Join / choose / ready | Space | N | A |
| Leave / back | E | M | B |
| Move | WASD | Arrows | Left stick |
| Sprint (uses stamina) | Double-tap W | Double-tap Up | Press left stick (until you stop), or push forward twice |
| Sneak | C (hold) | K (hold) | B (once to go down, again to get up) |
| Look | Mouse | Follows your enemy | Right stick |
| Attack | Left click | , | RT |
| Heavy attack | F | . | RB |
| Block | Right click | / | LT |
| Jump / climb | Space | N | A |
| Dodge / slide | Left Shift | Right Shift | X |
| Shove | E | M | Y |
| Side weapon (switch) | Mouse wheel | J | LB (or D-pad up) |
| Lock on (if allowed) | Q | always on | Press right stick |
| Pause | Esc | Esc | Start |

On an iPad, use a keyboard (with or without a mouse) or a controller. There are no touch
controls yet, but menus can be tapped. To close the game, swipe it away.

Keys are named by their position on a US keyboard.

### Network game

One computer picks **Host a game**, the others **Join a game**. Games
on the same network are listed by themselves; otherwise type the address shown on the
host's screen. Up to 8 fighters (4 in the small arena), and split-screen players can join too.
All computers need the same version of the game.

To give the game to somebody else with a Mac, run `tools/mac.sh` and send them `build/mac/FightCraft.zip`, or
`FightCraft-Intel.zip` for an Intel Mac (macOS 11 or newer). They need nothing else. The first time, macOS blocks it: *System Settings > Privacy & Security > Open Anyway*.

The game uses UDP port 24545 (and 24546 and 24549 to find games).

## Arenas and weather

Every round gets a new arena, generated from a number (the seed). In the lobby the host can
type a number or any word to always get the same arena; 0 is the original courtyard. The pause
menu shows the number and can keep the arena for the next round.

**Weather** in the lobby or pause menu: sun, sunrise, rain, snow, ice, fog, Japanese garden or
Christmas, or a surprise each round. It changes the fight:

- **Snow and Christmas:** frozen lakes, where everybody skates. On ice it is hard to get going and harder to stop, you turn in wide curves and brake sideways before going back, a dodge
  glides, and shoves (and crates) go much further.
- **Ice:** everything is frozen and slippery: the ground, the walls, even crates and high platforms. Everybody gets
  ice skates for the round. Only the ground right around the fires is not slippery.
- **Rain:** the fires are out, but lightning strikes. A ring on the ground shows where: get out of it,
  or under a roof. It goes for people in chainmail and plate twice as often.
- **Fog:** nobody can lock on from far away.
- **Japanese garden:** wading through the pond slows you down and puts out flames. And now and then there is
  an **earthquake**: two seconds of rumbling, then three of shaking. Platforms that creak and crumble during
  the warning come down, crates tumble, and stone lanterns fall over and leave a fire burning. Brick walls
  crack, so that even a sword can break them. Whoever runs or attacks may stumble; sneak to stay steady.

Christmas never comes up
by surprise: choose it, add a computer fighter, and you fight Santa. The second one is **Schmutzli**, with a birch switch
and walnuts and mandarins to throw; all others are elves.

From a terminal: `godot --path . -- seed=1234 weather=garden`

## Steal the crown

Press *Steal the crown* in the lobby, with *Each alone* or *Teams*. One crown lies in the middle of the arena, and
**wearing it scores a point a second**. Whoever has 30 first wins the round (20 with more than four sides). After
three minutes it is whoever has most.

- **Getting it off somebody:** a shove, a heavy blow, or anything that hurts a lot. It lands a few metres away.
- **Wearing it:** you cannot sprint or hide, and everybody sees where you are.
- **Falling:** you are back after four seconds with new arrows, and nobody can hurt you for a moment.
- In a team everybody's points count together, so protect whoever wears it.

## Hold the castle

Press *Hold the castle* in the lobby. Everybody defends the treasure in the middle together, also alone or with
computer fighters. Raiders come in waves, each bigger than the last. How many waves can you hold?

**Build.** Before each wave there is time to build. Everybody shares the same supplies.

| Piece | Cost | Good for |
|---|---|---|
| Palisade | 4 | Cheap, but raiders can climb over it |
| Stone wall | 8 | Too high to climb. Hammers break it, blades only scratch it |
| Gate | 10 | Only your side can walk, strike and shoot through it |
| Tower | 22 | Climb the ladder and shoot from the top |
| Ballista | 20 | Its bolts go through several raiders. Fits on top of a tower |

| | Mouse | Arrow keys | Controller |
|---|---|---|---|
| Choose a piece | Mouse wheel | `J` | LB |
| Build, or mend | Left click | `,` | RT |
| Turn it | `F` | `.` | RB |
| Take it away (you get back what it is still worth) | Right click | `/` | LT |
| Ready, let them come | `Q` | `L` | Press right stick |
| Take hold of a ballista, let go | `E` | `M` | Y |

**Defend.** Red arrows show where the next wave comes from. Raiders look for the easiest way in: around a wall, over it
or through it. A gap in the right place leads them where you want them. Each raider at the treasure carries gold away,
and the castle falls when it is all gone. Whoever falls is back after six seconds.

**Mend.** A beaten wave brings new supplies. Computer fighters defend and use ballistas, but building is up to you.

## Boss fight

*Boss fight* in the lobby puts everybody, people and computer fighters, on one side against a **giant Santa** or
a **dragon**. Press the card again to choose who it is, or *Surprise*.
Bosses get more health the more of you there are, and can also be fought alone.

- **Helping up:** whoever falls gets up again if a teammate stands next to them for three seconds. If everybody
  is down, the boss wins.
- Each quarter of its health a boss loses drops healing flasks. Win three times to be champions.

### Santa

- **Candy cane:** a long swing with a lot of warning. Step back or dodge: a shield alone will not hold for long. A parry makes him dizzy, and for
  two seconds everything hurts him half as much again.
- **Stomp and leap:** a glowing ring runs along the ground. Jump over it! A red circle shows where he will land.
- **Presents:** they explode. Red circles show where they come down.
- **Walls, poles and crates** do not stop him, and powder barrels hurt him too.
- At **half his health** he roars, then he is faster, strikes two or three times in a row and has Schmutzli and a few elves with him.

He is meant to be hard: keep moving, stay out of the red circles and help each other up. Hiding behind him does
not work, he stomps.

### The dragon

It circles out of reach, so take something to shoot or throw. The blue bar shows how fresh its wings are, a red
arrow where it is when you cannot see it.

- **Swooping:** a glowing strip on the ground shows where its fire will fall. Get out of it, or under a roof. The
  ground burns for a while, bushes burn down, and platforms burn until they fall.
- **Fireballs:** red circles show where they come down.
- **Bringing it down:** arrows, knives, powder barrels, or a blow from a platform as it flies past. With its wings
  torn it crashes and lies there dizzy: everything hurts it half as much again. Otherwise it lands by itself after a while.
- **On the ground:** it bites (a parry makes it dizzy), breathes fire (get behind it or a wall) and sweeps its tail
  (jump over it). Its **head** is where blows hurt most. When it takes off, everybody has new arrows.
- At **half its health** it is furious: faster, its fire burns longer, and it grabs people and carries them up. Roll away
  in time, press any buttons fast to break free, or hit it to free a friend. Otherwise it drops you.
- **Weather:** rain puts its fires out sooner, and its fire melts the ice.

## Twists

A bit more than one round in three has a silly rule, announced during the countdown. After three rounds
without one, the next always has a twist. All five come once, in any order, before one comes again:

- **Moon:** hardly any gravity. The giant Santa floats too.
- **Big heads:** blows from above and chops hurt more. BONK!
- **Hammer time:** everybody gets a warhammer for this round, whatever they crafted.
- **Glass:** one proper hit and you are out. Blocking, parrying and dodging still work.
- **Bouncy:** every hit sends you flying, and walls throw you back.

*Twist* in the lobby goes through surprise, always, never and every single twist. The host can change it later in
the pause menu, under *Next round*.

## Crafting

You have 100 gold per round for a handle, weapon head, material, extra, shield, armour and a
side weapon.
Damage, reach, speed and weight follow from the parts. First to 3 round wins is the champion.

At the workbench, up and down pick what to change, left and right what it becomes.

**Your fighter** is the workbench's second tab: press Q (arrow keys player: L,
controller: LB or RB) or click it. Pick a skin tone,
body, build, hair, face, beard, clothes, second colour, 13 kinds of shoes (from steel boots to bunny slippers), something for the back (wings, turtle
shell, wind-up key) and one of 18 silly hats (one of them is Lucy the toy poodle, who also has her own cloak under *On the back*), or let "Surprise me" decide. It only changes
looks, never the fight, and is remembered. Computer fighters dress themselves.

## Road to Glory

Every round earns glory: 10 for fighting, 15 for each enemy you defeat, 20 for winning and 50 more
for becoming champion. It never goes down, and unlocks 56 weapons, hats, skins, clothes and wings along
the road (see "Road to Glory" in the menu). Locked things can be tried on at the workbench, but not
taken into a fight. In the menu, grey mannequins show each reward; a padlock means still locked. Each computer has its own glory, shared by everybody who plays on it.

**Lock on:** *Settings* decides whether people may lock on to an enemy, so that the view follows them. Normally it
is *Off*. *Close only* works up to 6 m and not with bows and knives, *On* up to 25 m. The host's choice counts for
everybody, from the next round on. Whoever plays with the arrow keys always locks on, as they cannot look around.

**Health:** *Settings* has four amounts (normal is 125 points). The host's choice counts for everybody, from the next
round on. All settings are remembered, also the weather and twist chosen in the lobby.

**Computer fighters** can be easy, normal, hard or legendary: in the lobby, press one of the four pictures to add it
(press a fighter's picture to remove them). The pause menu changes them all at once.
Hard and legendary ones see your blows coming, strike back when you miss, turn arrows back at you, and are worth 1.5 and 2 times the glory (easy: 0.7).

In **teams**, hard and legendary ones play together, also with the people on their side. They go for one enemy at a time,
preferably one who is alone, hurt or already fighting you. One keeps the enemy busy while
the others strike or shoot, and whoever is badly hurt steps back. Legendary ones also come from different sides to get behind you, and set traps: one shows up and runs back past a bush
where the others are hiding. So stay with your friends, and do not run after somebody who runs away!

## Good to know

- Warhammers break stone walls quickly. Swords cannot. Anything breaks wood.
- Breaking the bottom of a wall brings the top down on whoever is there.
- **Parry:** raise your guard just before a blow lands (a fifth of a second) and it bounces off. It costs you
  nothing, and the attacker stands wide open, even with the heaviest hammer. A parried arrow flies back to
  the archer. Hammering the button does not work: leave half a second between tries. Shoves cannot be parried.
- **Spikes:** rows of stakes along the castle walls, and barricades in the open. Wading in hurts a little,
  being shoved or knocked in hurts a lot, so do not stand with your back to them.
- **Fire pits** set you alight. Roll (dodge) to put it out. You can also roll straight through.
- **Red barrels** are full of powder. Hit or shove one and the fuse burns for a second and a half; an arrow
  sets it off at once, and so does fire. The blast breaks walls and poles, a wall in between protects you,
  and your own barrel hurts you too, but not your team. Just walking into one is safe.
- The top right corner shows for a few seconds who defeated whom, and with what. If all your teammates
  are down, the game tells you that you are the last one left.
- Whoever sent somebody into spikes, fire or a blast gets the credit.
- Shove crates off the keep and walkways. A crate hurts if somebody else sent it at you
  or it fell from high up, never because you ran into it.
- You strike at the enemy you push towards, even behind you, without turning the camera first.
  With a controller or the arrow keys you also swing that way when nobody is near.
- Your movement picks the slash at an enemy in front of you: left or right cuts that way, forward
  chops (or thrusts with a lance), back cuts upwards and lifts people. Standing still alternates.
- Attack again near the end of a swing to chain blows. Attack while dodging for a sliding hit.
  Being chained? Each hit in a row staggers you less and you can dodge out at once; the third
  throws you clear and gives you a second in which blows hurt but cannot stagger you.
- Sneaking is slow but silent: no footsteps, nobody can lock on to you from afar, and computer
  fighters lose track of you. It rests you too, so you cannot dodge until you let go.
- Poles with a rope around them can be smashed by any weapon. The platform they hold creaks,
  then lands on whoever is below, followed by its crates.
- The katana cuts deepest out of a slide, but armour stops it far better than other weapons
  (plate takes off about 60% of each cut). It wants both hands, so a shield slows it.
- From Asia: nunchaku whirl around shields, sai block well without one, the bo staff sweeps wide and knocks
  people back, and the naginata is a blade made for the pole.
- Heavy weapons (hammer, axe, morningstar, long poles) are slow but hard to stop: once the swing is well
  under way, light blows still hurt but do not interrupt it. Dodge it first, then strike. Another
  heavy blow, or a hit before it gets going, does stop it. They also push through part of a block.
- **Weapons on a chain:** hold attack to whirl the head around you. Whoever steps into the circle on the
  ground is hit and pushed out, even in the middle of a heavy blow. Let go and the head shoots to the
  yellow mark; the longer you whirled (up to 1.5 seconds), the harder it hits. A quick tap is a short,
  weaker blow for close by. Whirling costs stamina; block or dodge to call it off. The strike also wraps
  around a shield or weapon that blocks it, which leaves that fighter open for a moment.
  Against it: keep out of the circle until they are out of breath, shoot, or parry the strike.
- Side weapons are for softening someone up from afar: throwing knives (4), throwing stars (8,
  quick but weak), a bow (6 arrows) or a crossbow (3 bolts). Press the switch button to take it, attack to throw, and switch again to put
  it away (even while it reloads). Bow and crossbow: hold attack to draw, let go to shoot. The ring around
  the crosshair turns gold at full strength; letting go early is weaker. Block or dodge to lower it unshot. When you run out you switch back by yourself. Walk over your own
  arrows, knives and stars that missed to pick them up.
- Attack in the air (jumping, or dropping off something) and you hold the weapon high, then drive
  it straight down into whoever is below. Hits from the air and from behind do extra damage.
- Beating someone gives you all your stamina back, and they drop a glowing green flask that
  heals 50. Anyone can grab it by walking over it, so with three or more players, hurry.
- Dead, with others still fighting? You watch one of them; the attack button shows the next.
- The more health somebody has lost, the bloodier they look.
- **Hide in a bush:** sneak or stand still inside it and enemies see nothing of you, not even your name. Teammates still
  do, and you can see out. The first blow within 1.5 seconds after coming out is a **surprise attack**: 1.8 times the damage, and it
  staggers. You are seen when you run, attack, burn or have just been hit, and somebody who bumps into the bush can find you.
  Every few seconds the leaves rustle, more often when you creep about. Legendary computer fighters lie in wait like this too.
- **Changed your mind?** Block while you are still winding up and the blow is called off: the guard goes up at once, but the
  stamina is spent. Good for fooling somebody into blocking too early. Once the weapon swings, there is no way back.
- Ladders and ledges up to about 2.5 m can be climbed. Jumping costs a
  little stamina, pulling yourself up a ledge a bit more, ladders nothing. The outer walls cannot
  be climbed.

The levels go up in steps: normal ones keep a cool head about half of the time, hard ones most of the time and
legendary ones always. Easy ones just swing at you, and hit more softly.

**Legendary computer fighters** have the same health, strength and speed as you, and their gear costs no more than the
100 points everybody has. They are good at fighting: they face you, turn your blow aside and strike when you cannot answer.
If you wait for them up on a platform, they may chop down its posts.

## Status

- [x] Crafting before the fight
- [x] Split screen, computer fighters, rounds
- [x] Climbing, crates, breakable walls
- [x] Sprinting, and sneaking without dodging (Davide)
- [x] Blood on the ground and on bodies (Davide), with a switch under Settings, next to sound and mouse speed
- [x] Breakable poles that bring down platforms and the crates on them (Davide)
- [x] Generated arenas, weather, Japanese garden and Christmas mode
- [x] Network play (Mac and iPad, either can host)
- [ ] Smoother network play on the iPad (it sometimes lags)
- [x] Side weapons: throwing knives, throwing stars, bow, crossbow
- [x] Heavy and chain weapons that stand a chance against fast ones
- [x] Nunchaku, sai, bo staff, naginata
- [x] Teams, and a big arena for up to eight
- [x] Three or more players: healing flasks (Davide), stamina back for the winner, watching the others once dead
- [x] Chains of hits you can escape from
- [x] Bodies with knees and elbows: running, jumping, landing, sliding, climbing
- [x] Make your own fighter: skin tone, clothes, body, hair, funny hats
- [x] Road to Glory: unlock gear and looks by fighting (Davide)
- [x] Difficulty of the computer fighters
- [x] Menus with pictures, a moving arena behind them, and full controller support (Davide)
- [x] Sounds for defeating somebody and for the champion; striking downwards from the air (Davide)
- [x] Real running with both feet off the ground (Davide)
- [x] Parrying, spikes, fire pits, powder barrels
- [x] Weather that matters: ice, lightning, earthquakes
- [x] Silly twists: moon, big heads, hammer time, glass, bouncy
- [x] Boss fight: everybody against a giant Santa, helping each other up
- [x] A second boss: a dragon
- [x] Steal the crown
- [x] Hold the castle: walls, gates, towers and ballistas
- [ ] Hold the castle: traps and more machines
- [ ] Hold the castle: build defences together against waves of enemies
- [x] Hiding in bushes, surprise attacks
- [x] Names of your own, floating over the fighters
- [x] Controllers (tried on the Mac), striking where you push the stick
- [x] iPad version with keyboard
- [x] Mouse on iPad, with the wheel
- [ ] Ready-made downloads for Linux, Mac and Windows
- [ ] Crafting during the fight
- [ ] Fantasy phase

## For developers

Godot 4.8, GDScript, no external assets: models and sounds are generated in code.
The host simulates everything; other computers send input and receive results. Local
play uses the same path.

| File in `scripts/` | Job |
|---|---|
| `game.gd` | Session, players, networking |
| `match.gd` | One round: rules, hits, arrows, effects |
| `fighter.gd`, `rig.gd` | Movement and combat; model and animation |
| `paths.gd` | The map computer fighters find their way with: walking, climbing, jumping down |
| `castle.gd`, `builder.gd`, `raider.gd` | Hold the castle: rules and pieces, building, the attackers |
| `crown.gd` | Steal the crown: points, losing it, coming back |
| `boss.gd`, `dragon.gd`, `dragon_body.gd` | The giant Santa; the dragon and its looks |
| `twists.gd` | Silly rules for a single round |
| `gear.gd` | Parts, stats, weapon models |
| `glory.gd`, `road.gd` | What glory unlocks; the walk past the rewards |
| `wardrobe.gd` | Looks: hair, faces, clothes, hats, wings |
| `arena.gd`, `prop.gd` | Arena generator, breakable walls, platforms, crates |
| `looks.gd` | Weather, garden and Christmas pieces, models of dangers and ice |
| `player_view.gd`, `dev.gd` | Camera and HUD; input devices |
| `main.gd`, `craft_panel.gd`, `ui.gd` | Menus and workbench |
| `strip.gd`, `icons.gd`, `backdrop.gd` | Rows of pictures; taking those pictures of the models; the arena behind the menus |
| `bot.gd` | Computer fighters |
| `squad.gd` | How they play together in a team |
| `tablet_mouse.gd`, `tools/ipad_mouse.swift` | Mouse support on iPad |

Automated checks: `godot --headless --path . -- rules` (other modes are listed in `tools/autotest.gd`).

## Recordings of fights

When a person fights against computer fighters, the device that hosts writes down who stood where, did what and got hurt
(folder `fights` in the game's own data folder). No names, nothing is sent anywhere, and only the last 40 fights are kept.
`tools/fights.py` sums them up. It shows how the computer fighters do against real people.
