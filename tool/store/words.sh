# The words over the stores' pictures and videos, by language and number:
# the six screens of test/showcase/store_test.dart. A phone breaks the line at
# the "/", a video of a desktop has it on one line.
# Each says what the screen under it shows, in plain words.
# No slogans: "all in one place", "seamless", three things in a row, "X, without
# Y" could stand over any app. No price, rank or "download now": the stores
# refuse them.
declare -A words=(
  [en_1]='A player for/your own music' [it_1]='Un player per/la tua musica'
  [en_2]='In the colour/of the album cover' [it_2]='Nel colore/della copertina'
  [en_3]='Synced/lyrics' [it_3]='Testi/sincronizzati'
  [en_4]='All the albums/in your library' [it_4]='Tutti gli album/della tua libreria'
  [en_5]='See what friends/are playing' [it_5]='Guarda cosa/ascoltano gli amici'
  [en_6]='Download albums/to play offline' [it_6]='Scarica gli album/e ascoltali offline'
)
ground='#E9E9EB'
ink='#111111'
font=assets/fonts/GoogleSansFlexDisplay-Bold.ttf

two_lines() { echo "${words[$1]/\//$'\n'}"; }
one_line() { echo "${words[$1]/\// }"; }
