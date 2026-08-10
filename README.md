# Pokérus

A rare Gen 2-style infection: wild battles have a small chance to give your
lead Pokémon **Pokérus**, doubling its stat-experience gain for good and
spreading to its neighbors in the party after every battle.

<img width="1024" height="768" alt="image" src="https://github.com/user-attachments/assets/33fa4239-0a2e-4e16-a564-65c3b4c0983e" />
<img width="1024" height="768" alt="image" src="https://github.com/user-attachments/assets/99786f59-c680-4b6e-9abd-29db980ddebb" />
<img width="1024" height="768" alt="image" src="https://github.com/user-attachments/assets/3a1dac9b-5351-4cb0-933c-0957837d9163" />
<img width="1024" height="768" alt="image" src="https://github.com/user-attachments/assets/0fb63feb-e54f-4af5-9e90-c35a0ad2bd00" />

Try it:

1. Install the mod and load a save.
2. Fight wild Pokémon. About 1 in 300 wild encounters infects your lead
   Pokémon on the spot -- watch for the "A rare virus has infected your
   lead POKéMON!" message.
3. Keep battling. The infection spreads to the party members in the
   adjacent slots after every battle, and any Pokémon that has ever had it
   keeps earning double stat exp forever, even after it cures.

## How it works

- **Catching it**: only a wild battle can start an infection, and only your
  active lead Pokémon can catch it -- one roll per wild battle, skipped
  entirely if that Pokémon has ever had Pokérus before.
- **The boost**: while infected *or* cured, a Pokémon earns double stat
  experience from anything that pays it during a battle -- solo fights, EXP
  Share, bench passes, whatever split is active.
- **Spreading**: after each battle, every still-infected Pokémon spreads
  the virus to its immediate party neighbors (one slot up, one slot down)
  that have never had it. A cured Pokémon is immune to reinfection.
- **Curing**: the infection runs for 1-4 battles, then cures on its own.
  Curing stops the spreading and the countdown -- the doubled stat exp
  stays forever.

## Summary screen icon

A small virus badge appears on a Pokémon's stats page (page 1 of the
summary screen), directly under the first letter of its name -- the one
empty cell in that row, left of the level readout. It only shows up on a
Pokémon that has (or had) Pokérus:

- **Infected**: yellow, pulsing.
- **Cured**: yellow, static -- still marks the permanent stat exp
  boost even after the countdown runs out.

## OPTIONS rows

- **ALWAYS INFECT** (ON/OFF, default OFF) -- for testing. While ON, every
  wild battle infects your lead Pokémon outright, skipping the rate roll
  entirely (a Pokémon that already had Pokérus is still immune). Resets to
  OFF on restart -- it isn't written to the save file, so it can't be left
  on by accident.
- **INFECT RATE** (NORMAL/2X/5X/10X, default NORMAL) -- multiplies the
  base 1-in-300 catch chance. Has no effect while ALWAYS INFECT is ON.
