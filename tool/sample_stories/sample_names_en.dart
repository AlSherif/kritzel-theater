// SPDX-License-Identifier: AGPL-3.0-or-later

// The English names of the sample figures (plan sample-pack-artefacts, Decision 8; owner,
// 2026-12-26): the recorded scan answers are German, as if a German family had scanned the
// made-up drawings; the pack's figures carry these names instead, so the English sample stories
// show the same names in the library as on stage. One entry per sample figure id (made-up
// drawings only); null where the scan named none (the figure stays unnamed). The builder fails
// for a sample figure without an entry.

const sampleNamesEn = <String, String?>{
  // knights-and-dragon-sideways
  'sample-knights-0': 'Red Knight', // Ritter Rot
  'sample-knights-1': 'Yellow Knight', // Ritter Gelb
  'sample-knights-2': 'little knight', // kleiner Ritter
  'sample-knights-3': 'green dragon', // grüner Drache
  'sample-knights-4': 'the castle', // die Burg
  'sample-knights-5': 'the sun', // die Sonne
  // dog-on-a-rug-sideways
  'sample-dog-0': 'the dog', // der Hund
  'sample-dog-1': 'the bone', // der Knochen
  'sample-dog-2': 'the ball', // der Ball
  'sample-dog-3': 'the bowl', // der Napf
  // painted-elephant-with-balloons
  'sample-elephant-0': 'the blue elephant', // der blaue Elefant
  'sample-elephant-1': 'red balloon', // roter Ballon
  'sample-elephant-2': 'yellow balloon', // gelber Ballon
  'sample-elephant-3': 'blue balloon', // blauer Ballon
  'sample-elephant-4': 'the sun', // die Sonne
  'sample-elephant-5': 'the grass', // das Gras
  // pencil-robots-sideways
  'sample-robots-0': 'Robot', // Roboter
  'sample-robots-1': 'alien with antennae', // Alien mit Fühlern
  'sample-robots-2': 'alien with three eyes', // Alien mit drei Augen
  'sample-robots-3': 'robot dog', // Roboter-Hund
  'sample-robots-4': 'rocket', // Rakete
  'sample-robots-5': 'planet with a ring', // Planet mit Ring
  'sample-robots-6': null, // a star, unnamed
  'sample-robots-7': null, // a star, unnamed
  'sample-robots-8': null, // a star, unnamed
  'sample-robots-9': 'Little flag', // Kleine Flagge
  // sea-animals-in-tanks
  'sample-tanks-0': 'the orange octopus', // der orange Oktopus
  'sample-tanks-1': 'the yellow striped fish', // der gelbe Streifenfisch
  'sample-tanks-2': 'the little starfish', // der kleine Seestern
  'sample-tanks-3': 'the red crab', // der rote Krebs
  'sample-tanks-4': 'the grey stone', // der graue Stein
  'sample-tanks-5': 'the green seaweed', // die grünen Algen
  'sample-tanks-6': 'the lamp', // die Lampe
  'sample-tanks-7': 'the blue fish', // der blaue Fisch
  'sample-tanks-8': 'the green fish', // der grüne Fisch
  'sample-tanks-9': 'the purple castle', // die Lila-Burg
  // boy-in-the-kitchen
  'sample-kitchen-0': 'the happy child', // das fröhliche Kind
  'sample-kitchen-1': 'the orange cat', // die orange Katze
  'sample-kitchen-2': 'the birthday cake', // der Geburtstagskuchen
  'sample-kitchen-3': 'the little table', // der kleine Tisch
  'sample-kitchen-4': 'the fridge', // der Kühlschrank
  'sample-kitchen-5': 'the stove', // der Herd
  'sample-kitchen-6': 'the lamp', // die Lampe
  'sample-kitchen-7': 'the window', // das Fenster
  'sample-kitchen-8': 'the moon', // der Mond
  'sample-kitchen-9': 'the clock', // die Uhr
  'sample-kitchen-10': 'the shelf with cups', // das Regal mit Tassen
  'sample-kitchen-11': 'the chair', // der Stuhl
  'sample-kitchen-12': 'the bowl', // die Schüssel
  // boats-on-the-lake
  'sample-boats-0': 'the sailboat', // das Segelboot
  'sample-boats-1': 'the big ship', // das große Schiff
  'sample-boats-2': 'the rowing boat', // das Ruderboot
  'sample-boats-3': 'the rower', // der Ruderer
  'sample-boats-4': 'the duck', // die Ente
  'sample-boats-5': 'the fish', // der Fisch
  'sample-boats-7': 'the sun', // die Sonne
  'sample-boats-8': 'the cloud', // die Wolke
  'sample-boats-9': 'the seagull', // die Möwe
  'sample-boats-10': 'the buoy', // die Boje
  // street-with-cars-sideways
  'sample-street-0': 'the sun', // die Sonne
  'sample-street-1': 'the cloud', // die Wolke
  'sample-street-2': null, // a little bird, unnamed
  'sample-street-3': 'the house with the red roof', // das Haus mit rotem Dach
  'sample-street-4': 'the tall house', // das hohe Haus
  'sample-street-5': 'the tree', // der Baum
  'sample-street-6': 'the street lamp', // die Straßenlaterne
  'sample-street-7': 'the red car', // das rote Auto
  'sample-street-8': 'the yellow bus', // der gelbe Bus
  'sample-street-9':
      'the child on the bike', // das Kind auf dem Rad (the family's name)
  'sample-street-10':
      'the girl by the path', // das Mädchen am Weg (the family's name)
};
