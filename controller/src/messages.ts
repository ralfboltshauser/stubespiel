// Text owned by the phone. The TV supplies game titles, prompts and answers.
export const languages = ['de', 'en', 'fr', 'it', 'es'] as const
export type Language = (typeof languages)[number]
export const languageNames = {
  de: 'Deutsch', en: 'English', fr: 'Français', it: 'Italiano', es: 'Español',
}

type Row = [de: string, en: string, fr: string, it: string, es: string]
export const messages = {
  description: [
    'Dein Handy als Controller für Stubespiel am Fernseher.',
    'Use your phone to play Stubespiel on TV.',
    'Joue à Stubespiel sur la télé avec ton téléphone.',
    'Usa il telefono per giocare a Stubespiel sulla TV.',
    'Usa el móvil para jugar a Stubespiel en la tele.',
  ],
  language: ['Sprache', 'Language', 'Langue', 'Lingua', 'Idioma'],
  roomLanguage: ['Sprache für alle', 'Language for everyone', 'Langue du groupe', 'Lingua per tutti', 'Idioma para todos'],
  editName: [
    '{}, Name oder Bild ändern', '{}, change name or picture', '{}, modifier le nom ou l’image',
    '{}, cambia nome o immagine', '{}, cambiar nombre o imagen',
  ],
  save: ['Speichern', 'Save', 'Enregistrer', 'Salva', 'Guardar'],
  soon: ['Gleich geht’s los', 'Starting soon', 'Ça va commencer', 'Tra poco si inizia', 'Ya casi empezamos'],
  watch: ['Schau auf den Fernseher.', 'Look at the TV.', 'Regarde la télé.', 'Guarda la TV.', 'Mira la tele.'],
  connecting: ['Verbinde', 'Connecting', 'Connexion en cours', 'Connessione in corso', 'Conectando'],
  connected: ['Verbunden', 'Connected', 'Connexion établie', 'Connessione riuscita', 'Conexión establecida'],
  reconnect: ['Verbinde neu …', 'Reconnecting…', 'Reconnexion…', 'Riconnessione…', 'Reconectando…'],
  newCode: ['Neuer Code', 'New code', 'Nouveau code', 'Nuovo codice', 'Nuevo código'],
  connectingTv: ['Verbinde mit dem Fernseher …', 'Connecting to the TV…', 'Connexion à la télé…', 'Connessione alla TV…', 'Conectando con la tele…'],
  refused: [
    'Der Verbindungsdienst im Internet antwortet gerade nicht. Wir versuchen es automatisch weiter.',
    'The connection service isn’t responding. We’ll keep trying automatically.',
    'Le service de connexion ne répond pas. On réessaie automatiquement.',
    'Il servizio di connessione non risponde. Riproviamo in automatico.',
    'El servicio de conexión no responde. Seguiremos intentándolo automáticamente.',
  ],
  slow: [
    'Das dauert länger als sonst. Ist dein Handy im gleichen WLAN wie der Fernseher?',
    'This is taking longer than usual. Are your phone and TV on the same Wi-Fi?',
    'Ça prend plus de temps que prévu. Ton téléphone et la télé sont sur le même Wi-Fi ?',
    'Ci vuole più tempo del solito. Il telefono e la TV sono sulla stessa rete Wi-Fi?',
    'Esto tarda más de lo normal. ¿El móvil y la tele están en la misma red wifi?',
  ],
  code: ['Code {}', 'Code {}', 'Code {}', 'Codice {}', 'Código {}'],
  back: ['Zurück', 'Back', 'Retour', 'Indietro', 'Volver'],
  full: ['Das Sofa ist voll', 'The sofa is full', 'Le canapé est plein', 'Il divano è pieno', 'El sofá está lleno'],
  fullHint: [
    'Es spielen schon zehn Leute mit. Sobald ein Platz frei ist, kannst du dazukommen.',
    'Ten people are already playing. You can join as soon as a seat opens up.',
    'Dix personnes jouent déjà. Tu peux les rejoindre dès qu’une place se libère.',
    'Ci sono già dieci persone in gioco. Puoi unirti appena si libera un posto.',
    'Ya hay diez personas jugando. Podrás unirte en cuanto quede un sitio libre.',
  ],
  retry: ['Nochmals versuchen', 'Try again', 'Réessayer', 'Riprova', 'Reintentar'],
  kicked: ['Du bist nicht mehr dabei', 'You’ve left the game', 'Tu as quitté la partie', 'Non sei più in gioco', 'Ya no estás en la partida'],
  kickedHint: ['Der Fernseher hat deinen Platz freigegeben.', 'The TV has freed up your seat.', 'La télé a libéré ta place.', 'La TV ha liberato il tuo posto.', 'La tele ha liberado tu sitio.'],
  rejoin: ['Wieder mitspielen', 'Rejoin', 'Revenir dans la partie', 'Rientra in gioco', 'Volver a la partida'],
  elsewhere: ['In einem anderen Tab offen', 'Open in another tab', 'Partie ouverte dans un autre onglet', 'Partita aperta in un’altra scheda', 'Partida abierta en otra pestaña'],
  elsewhereHint: [
    'Du spielst gerade in einem anderen Fenster auf diesem Handy.',
    'You’re playing in another window on this phone.',
    'Tu joues dans une autre fenêtre sur ce téléphone.',
    'Stai giocando in un’altra finestra su questo telefono.',
    'Estás jugando en otra ventana de este móvil.',
  ],
  playHere: ['Hier weiterspielen', 'Keep playing here', 'Continuer ici', 'Continua qui', 'Seguir jugando aquí'],
  join: ['Mitspielen', 'Join game', 'Rejoindre la partie', 'Entra in gioco', 'Unirme a la partida'],
  tvCode: ['Code vom Fernseher', 'Code on the TV', 'Code sur la télé', 'Codice sulla TV', 'Código de la tele'],
  noTv: [
    'Kein Fernseher mit diesem Code gefunden. Stimmen die vier Buchstaben?',
    'No TV found with this code. Are the four letters correct?',
    'Aucune télé trouvée avec ce code. Vérifie les quatre lettres.',
    'Nessuna TV trovata con questo codice. Controlla le quattro lettere.',
    'No se encontró ninguna tele con ese código. Comprueba las cuatro letras.',
  ],
  edit: ['ändern', 'change', 'modifier', 'modifica', 'cambiar'],
  yourName: ['Dein Name', 'Your name', 'Ton prénom', 'Il tuo nome', 'Tu nombre'],
  example: ['z. B. Vreni', 'e.g. Sam', 'p. ex. Camille', 'es. Luca', 'p. ej. Ana'],
  picture: ['Dein Bild', 'Your picture', 'Ton image', 'La tua immagine', 'Tu imagen'],

  // Face IDs also identify the corresponding image files.
  kuh: ['Kuh', 'Cow', 'Vache', 'Mucca', 'Vaca'],
  fondue: ['Fondue', 'Fondue', 'Fondue', 'Fonduta', 'Fondue'],
  raclette: ['Raclette', 'Raclette', 'Raclette', 'Raclette', 'Raclette'],
  steinbock: ['Steinbock', 'Ibex', 'Bouquetin', 'Stambecco', 'Íbice'],
  schoggi: ['Schoggi', 'Chocolate', 'Chocolat', 'Cioccolato', 'Chocolate'],
  gipfeli: ['Gipfeli', 'Croissant', 'Croissant', 'Cornetto', 'Cruasán'],
  samichlaus: ['Samichlaus', 'Santa Claus', 'Père Noël', 'Babbo Natale', 'Papá Noel'],
  wichtel: ['Wichtel', 'Elf', 'Lutin', 'Elfo', 'Duende'],
  skifahrer: ['Skifahrer', 'Skier', 'Skieur', 'Sciatore', 'Esquiador'],
  bergfuehrer: ['Bergführer', 'Mountain guide', 'Guide de montagne', 'Guida alpina', 'Guía de montaña'],
  grosi: ['Grosi', 'Grandma', 'Mamie', 'Nonna', 'Abuela'],
  koch: ['Koch', 'Chef', 'Cuisinier', 'Cuoco', 'Cocinero'],
  punk: ['Punk', 'Punk', 'Punk', 'Punk', 'Punk'],
  pirat: ['Pirat', 'Pirate', 'Pirate', 'Pirata', 'Pirata'],
  taucher: ['Taucher', 'Diver', 'Plongeur', 'Sub', 'Buceador'],
  geschmolzen: ['Geschmolzen', 'Melting face', 'Visage qui fond', 'Faccina che si scioglie', 'Cara derritiéndose'],
  verkehrt: ['Kopfüber', 'Upside down', 'À l’envers', 'A testa in giù', 'Al revés'],
  eule: ['Eule', 'Owl', 'Hibou', 'Gufo', 'Búho'],
  koenigin: ['Königin', 'Queen', 'Reine', 'Regina', 'Reina'],

  // Lobby
  askMotion: [
    'Darf das Handy deine Bewegung spüren?', 'May we use your phone’s motion sensor?',
    'Ton téléphone peut-il détecter tes mouvements ?', 'Il telefono può rilevare i tuoi movimenti?',
    '¿Puede el móvil detectar tus movimientos?',
  ],
  motionHint: [
    'In manchen Spielen schwingst oder neigst du es. Tippe danach auf «Erlauben».',
    'Some games use swings or tilts. Tap “Allow” when asked.',
    'Dans certains jeux, tu bouges ou inclines ton téléphone. Appuie ensuite sur « Autoriser ».',
    'In alcuni giochi muovi o inclini il telefono. Poi tocca «Consenti».',
    'En algunos juegos mueves o inclinas el móvil. Cuando te pregunte, toca «Permitir».',
  ],
  enableMotion: ['Bewegung einschalten', 'Enable motion', 'Activer le mouvement', 'Attiva il movimento', 'Activar movimiento'],
  later: ['Später', 'Later', 'Plus tard', 'Più tardi', 'Más tarde'],
  joined: ['Du bist dabei!', 'You’re in!', 'Tu es dans la partie !', 'Sei in gioco!', '¡Ya estás dentro!'],
  titles: ['Deine Titel heute', 'Your titles today', 'Tes titres du jour', 'I tuoi titoli di oggi', 'Tus títulos de hoy'],
  filter: ['Spiele filtern', 'Filter games', 'Filtrer les jeux', 'Filtra i giochi', 'Filtrar juegos'],
  all: ['Alle', 'All', 'Tous', 'Tutti', 'Todos'],
  new: ['Neu', 'New', 'Nouveaux', 'Nuovi', 'Nuevos'],
  party: ['Party', 'Party', 'Fête', 'Festa', 'Fiesta'],
  sport: ['Sport', 'Sports', 'Sport', 'Sport', 'Deporte'],
  pickQuestion: ['Was spielen wir?', 'What shall we play?', 'On joue à quoi ?', 'A cosa giochiamo?', '¿A qué jugamos?'],
  games: ['Spiele', 'Games', 'Jeux', 'Giochi', 'Juegos'],
  surprise: ['Überraschung', 'Surprise', 'Surprise', 'Sorpresa', 'Sorpresa'],
  surpriseHint: ['Das Los wählt ein Spiel', 'Pick a game at random', 'Un jeu tiré au sort', 'Un gioco a caso', 'Un juego al azar'],
  missingOne: ['Noch eine Person nötig', 'Need one more player', 'Il manque une personne', 'Manca una persona', 'Falta una persona'],
  missing: ['Noch {} Personen nötig', 'Need {} more players', 'Il manque {} personnes', 'Mancano {} persone', 'Faltan {} personas'],
  won: ['Gewonnen von {}', 'Won by {}', 'Victoire de {}', 'Ha vinto {}', 'Ganó {}'],
  played: ['Schon gespielt', 'Already played', 'Déjà joué', 'Già giocato', 'Ya se ha jugado'],
  starting: ['Startet …', 'Starting…', 'Ça commence…', 'Si comincia…', 'Empezando…'],
  go: ['Los geht’s!', 'Let’s play!', 'C’est parti !', 'Via!', '¡A jugar!'],
  pickGame: ['Wähle ein Spiel', 'Choose a game', 'Choisis un jeu', 'Scegli un gioco', 'Elige un juego'],
  awards: ['Siegerehrung', 'Awards', 'Remise des prix', 'Premiazione', 'Entrega de premios'],

  // Answers and scores
  sent: ['Geschickt!', 'Sent!', 'Envoyé !', 'Inviato!', '¡Enviado!'],
  send: ['Abschicken', 'Send', 'Envoyer', 'Invia', 'Enviar'],
  write: ['Hier schreiben', 'Type here', 'Écris ici', 'Scrivi qui', 'Escribe aquí'],
  left: ['noch {}', '{} left', 'Encore {}', 'Ancora {}', 'Disponibles: {}'],
  drawing: ['Zeichnung', 'Drawing', 'Dessin', 'Disegno', 'Dibujo'],
  less: ['Weniger', 'Less', 'Moins', 'Meno', 'Menos'],
  more: ['Mehr', 'More', 'Plus', 'Più', 'Más'],
  min: ['Mindestens {}', 'At least {}', 'Au moins {}', 'Almeno {}', 'Mínimo {}'],
  max: ['Höchstens {}', 'At most {}', 'Au maximum {}', 'Al massimo {}', 'Máximo {}'],
  decimal: ['Dezimalpunkt', 'Decimal point', 'Virgule', 'Virgola', 'Coma decimal'],
  sign: ['Vorzeichen', 'Change sign', 'Changer de signe', 'Cambia segno', 'Cambiar signo'],
  delete: ['Löschen', 'Delete', 'Effacer', 'Cancella', 'Borrar'],
  rank: ['{}. Platz', 'Place {}', 'Place n° {}', '{}° posto', 'Puesto {}'],
  point: ['Punkt', 'point', 'point', 'punto', 'punto'],
  points: ['Punkte', 'points', 'points', 'punti', 'puntos'],

  // Reactions and settings
  cheer: ['Auf den Fernseher schicken', 'Send to TV', 'Envoyer à la télé', 'Invia alla TV', 'Enviar a la tele'],
  laugh: ['Lachen', 'Laugh', 'Rire', 'Risata', 'Risa'],
  clap: ['Klatschen', 'Clap', 'Applaudir', 'Applauso', 'Aplauso'],
  gasp: ['Staunen', 'Gasp', 'Surprise', 'Stupore', 'Asombro'],
  fire: ['Feuer', 'Fire', 'Feu', 'Fuoco', 'Fuego'],
  heart: ['Herz', 'Heart', 'Cœur', 'Cuore', 'Corazón'],
  cheese: ['Käse', 'Cheese', 'Fromage', 'Formaggio', 'Queso'],
  exitFull: ['Vollbild beenden', 'Exit full screen', 'Quitter le plein écran', 'Esci da schermo intero', 'Salir de pantalla completa'],
  fullscreen: ['Vollbild', 'Full screen', 'Plein écran', 'Schermo intero', 'Pantalla completa'],
  iphone: ['Vollbild auf dem iPhone', 'Full screen on iPhone', 'Plein écran sur iPhone', 'Schermo intero su iPhone', 'Pantalla completa en el iPhone'],
  tap: ['Tippe auf', 'Tap', 'Appuie sur', 'Tocca', 'Toca'],
  share: ['Teilen', 'Share', 'Partager', 'Condividi', 'Compartir'],
  choose: ['Wähle', 'Choose', 'Choisis', 'Scegli', 'Elige'],
  homeScreen: ['Zum Home-Bildschirm', 'Add to Home Screen', 'Sur l’écran d’accueil', 'Aggiungi alla schermata Home', 'Añadir a pantalla de inicio'],
  openIcon: ['Öffne Stubespiel über das neue Bild', 'Open Stubespiel with the new icon', 'Ouvre Stubespiel avec la nouvelle icône', 'Apri Stubespiel dalla nuova icona', 'Abre Stubespiel con el nuevo icono'],
  gotIt: ['Verstanden', 'Got it', 'Compris', 'Capito', 'Entendido'],
  sound: ['Ton einstellen', 'Sound settings', 'Réglages du son', 'Impostazioni audio', 'Ajustes de sonido'],
  tvSound: ['Ton am Fernseher', 'TV sound', 'Son de la télé', 'Audio della TV', 'Sonido de la tele'],
  music: ['Musik', 'Music', 'Musique', 'Musica', 'Música'],
  effects: ['Effekte', 'Effects', 'Effets', 'Effetti', 'Efectos'],
  thisPhone: ['Dieses Handy', 'This phone', 'Ce téléphone', 'Questo telefono', 'Este móvil'],
  vibration: ['Vibration', 'Vibration', 'Vibrations', 'Vibrazione', 'Vibración'],
  extraTime: ['Mehr Zeit zum Antworten', 'Extra time to answer', 'Plus de temps pour répondre', 'Più tempo per rispondere', 'Más tiempo para responder'],
  easyFirst: ['Zum Einstieg', 'Easy start', 'Pour débuter', 'Per iniziare', 'Para empezar'],
  sendingToTV: ['Wird gesendet …', 'Sending to TV…', 'Envoi à la télé…', 'Invio alla TV…', 'Enviando a la tele…'],
  phoneSound: ['Töne auf diesem Handy', 'Sounds on this phone', 'Sons sur ce téléphone', 'Suoni su questo telefono', 'Sonidos en este móvil'],
  done: ['Fertig', 'Done', 'Terminé', 'Fatto', 'Listo'],
  off: ['aus', 'off', 'muet', 'muto', 'silencio'],

  // Drawing
  black: ['Schwarz', 'Black', 'Noir', 'Nero', 'Negro'],
  red: ['Rot', 'Red', 'Rouge', 'Rosso', 'Rojo'],
  blue: ['Blau', 'Blue', 'Bleu', 'Blu', 'Azul'],
  green: ['Grün', 'Green', 'Vert', 'Verde', 'Verde'],
  yellow: ['Gelb', 'Yellow', 'Jaune', 'Giallo', 'Amarillo'],
  brown: ['Braun', 'Brown', 'Marron', 'Marrone', 'Marrón'],
  thin: ['Dünn', 'Thin', 'Fin', 'Sottile', 'Fino'],
  thick: ['Dick', 'Thick', 'Épais', 'Spesso', 'Grueso'],
  nice: ['Schönes Bild!', 'Nice drawing!', 'Joli dessin !', 'Bel disegno!', '¡Qué buen dibujo!'],
  canvas: ['Zeichenfläche', 'Drawing area', 'Zone de dessin', 'Area di disegno', 'Área de dibujo'],
  color: ['Farbe', 'Colour', 'Couleur', 'Colore', 'Color'],
  pen: ['Stift', 'Pen', 'Crayon', 'Penna', 'Lápiz'],
  undo: ['Rückgängig', 'Undo', 'Annuler', 'Annulla', 'Deshacer'],
  clear: ['Leeren', 'Clear', 'Effacer', 'Cancella', 'Borrar'],

  // Recording
  noRecord: [
    'Dieses Handy kann hier nicht aufnehmen.', 'This phone can’t record here.',
    'Impossible d’enregistrer ici sur ce téléphone.', 'Qui non puoi registrare con questo telefono.',
    'Este móvil no puede grabar aquí.',
  ],
  louder: [
    'Ich habe nichts gehört. Sing etwas lauter!', 'I didn’t hear anything. Sing a little louder!',
    'Je n’ai rien entendu. Chante un peu plus fort !', 'Non ho sentito nulla. Canta un po’ più forte!',
    'No he oído nada. ¡Canta un poco más fuerte!',
  ],
  micBlocked: [
    'Das Mikrofon ist gesperrt. Erlaube es, oder gib weiter.', 'The microphone is blocked. Allow access or pass.',
    'Le micro est bloqué. Autorise l’accès ou passe ton tour.', 'Il microfono è bloccato. Consenti l’accesso o passa.',
    'El micrófono está bloqueado. Permite el acceso o pasa el turno.',
  ],
  happy: ['Zufrieden damit?', 'Happy with that?', 'Ça te plaît ?', 'Ti piace?', '¿Te gusta?'],
  sing: ['Jetzt singen!', 'Sing now!', 'Chante maintenant !', 'Canta ora!', '¡Canta ahora!'],
  tapDone: ['Tippe, wenn du fertig bist.', 'Tap when you’re done.', 'Appuie quand tu as fini.', 'Tocca quando hai finito.', 'Toca cuando termines.'],
  opening: ['Mikrofon wird geöffnet …', 'Opening microphone…', 'Activation du micro…', 'Attivazione del microfono…', 'Activando el micrófono…'],
  sending: ['Wird geschickt …', 'Sending…', 'Envoi…', 'Invio…', 'Enviando…'],
  tapMic: ['Tippe aufs Mikrofon und sing los.', 'Tap the mic and start singing.', 'Appuie sur le micro et chante.', 'Tocca il microfono e canta.', 'Toca el micrófono y canta.'],
  singAgain: ['Nochmals singen', 'Sing again', 'Rechanter', 'Canta di nuovo', 'Volver a cantar'],
  record: ['Aufnehmen', 'Record', 'Enregistrer', 'Registra', 'Grabar'],
  listen: ['Nochmals anhören', 'Listen again', 'Réécouter', 'Riascolta', 'Volver a escuchar'],
  skipSong: ['Lieber nicht singen', 'Skip singing', 'Passer mon tour', 'Preferisco non cantare', 'Prefiero no cantar'],

  // Motion and touch controls
  motionNeeded: [
    'Dafür muss das Handy deine Bewegung spüren. Tippe danach auf «Erlauben».',
    'Your phone needs to sense your movements. Tap “Allow” when asked.',
    'Ton téléphone doit détecter tes mouvements. Appuie ensuite sur « Autoriser ».',
    'Il telefono deve rilevare i tuoi movimenti. Poi tocca «Consenti».',
    'El móvil tiene que detectar tus movimientos. Cuando te pregunte, toca «Permitir».',
  ],
  useTouch: ['Lieber mit dem Finger', 'Use touch controls', 'Jouer avec le doigt', 'Gioca con il dito', 'Jugar con el dedo'],
  useMotion: ['Mit Bewegung spielen', 'Use motion controls', 'Jouer en bougeant', 'Gioca con il movimento', 'Jugar con movimiento'],
  thrown: ['Und los!', 'Off it goes!', 'C’est parti !', 'Via!', '¡Allá va!'],
  aim: ['Zieh den Strich auf dein Ziel', 'Drag the line to your target', 'Fais glisser la ligne vers la cible', 'Trascina la linea sul bersaglio', 'Arrastra la línea al objetivo'],
  swingForward: [
    'Knopf halten, Arm nach vorne schwingen', 'Hold the button and swing your arm forward',
    'Garde le doigt appuyé et lance le bras en avant', 'Tieni premuto e slancia il braccio in avanti',
    'Mantén pulsado y mueve el brazo hacia delante',
  ],
  holdRelease: [
    'Knopf halten, im hellen Feld loslassen', 'Hold the button and release in the light zone',
    'Garde le doigt appuyé et relâche dans la zone claire', 'Tieni premuto e rilascia nella zona chiara',
    'Mantén pulsado y suelta en la zona clara',
  ],
  curveWrist: [
    'Dreh beim Schwingen das Handgelenk für eine Kurve.', 'Turn your wrist as you swing to add a curve.',
    'Tourne le poignet en lançant pour donner de l’effet.', 'Ruota il polso durante il lancio per dare effetto.',
    'Gira la muñeca al lanzar para dar efecto.',
  ],
  curveTouch: [
    'Zieh beim Halten zur Seite für eine Kurve.', 'Drag sideways while holding to add a curve.',
    'Glisse sur le côté sans relâcher pour donner de l’effet.', 'Trascina di lato senza rilasciare per dare effetto.',
    'Arrastra hacia un lado sin soltar para dar efecto.',
  ],
  direction: ['Richtung', 'Direction', 'Direction', 'Direzione', 'Dirección'],
  dragAim: ['ziehen zum Zielen', 'drag to aim', 'glisse pour viser', 'trascina per mirare', 'arrastra para apuntar'],
  swing: ['Jetzt schwingen!', 'Swing now!', 'Lance maintenant !', 'Lancia ora!', '¡Lanza ahora!'],
  missed: [
    'Kein Schwung gespürt. Nochmals halten', 'No swing detected. Hold again',
    'Aucun mouvement détecté. Reste appuyé', 'Nessun movimento. Tieni premuto di nuovo',
    'Sin movimiento. Vuelve a mantener pulsado',
  ],
  holdSwing: ['Halten und schwingen', 'Hold and swing', 'Maintiens et lance', 'Tieni premuto e lancia', 'Mantén pulsado y lanza'],
  release: ['Im hellen Feld loslassen!', 'Release in the light zone!', 'Relâche dans la zone claire !', 'Rilascia nella zona chiara!', '¡Suelta en la zona clara!'],
  power: ['Halten für Kraft', 'Hold for power', 'Maintiens pour doser la force', 'Tieni premuto per caricare', 'Mantén pulsado para cargar'],
  stopped: ['Gestoppt', 'Stopped', 'Arrêté', 'Fermo', 'Parado'],
  rub: [
    'Hier schnell hin und her reiben', 'Rub back and forth here quickly', 'Frotte vite ici en faisant des allers-retours',
    'Strofina qui avanti e indietro velocemente', 'Frota aquí rápido de un lado a otro',
  ],
  stop: ['Stopp', 'Stop', 'Stop', 'Stop', 'Parar'],
  boost: ['Schub', 'Boost', 'Turbo', 'Turbo', 'Turbo'],
  drag: ['Hier ziehen', 'Drag here', 'Glisse ici', 'Trascina qui', 'Arrastra aquí'],
  shake: [
    'Schüttle das Handy. Zum Stoppen ganz still halten.', 'Shake your phone. Hold it still to stop.',
    'Secoue ton téléphone. Pour t’arrêter, garde-le immobile.', 'Scuoti il telefono. Tienilo fermo per fermarti.',
    'Agita el móvil. Para parar, déjalo quieto.',
  ],
  rubStop: [
    'Reib übers Feld. Zum Stoppen Finger weg.', 'Rub the pad. Lift your finger to stop.',
    'Frotte la zone. Lève le doigt pour t’arrêter.', 'Strofina il riquadro. Alza il dito per fermarti.',
    'Frota la zona. Levanta el dedo para parar.',
  ],
  lean: ['Neig das Handy nach links oder rechts.', 'Tilt your phone left or right.', 'Incline ton téléphone à gauche ou à droite.', 'Inclina il telefono a sinistra o a destra.', 'Inclina el móvil a la izquierda o a la derecha.'],
  rubSpeed: [
    'Für Tempo reiben, dann links oder rechts ziehen.', 'Rub to speed up, then drag left or right.',
    'Frotte pour accélérer, puis glisse à gauche ou à droite.', 'Strofina per accelerare, poi trascina a sinistra o a destra.',
    'Frota para acelerar y arrastra a izquierda o derecha.',
  ],
  steer: ['Ziehen zum Lenken', 'Drag to steer', 'Glisse pour tourner', 'Trascina per sterzare', 'Arrastra para girar'],
  wheel: [
    'Halte das Handy quer, wie ein Lenkrad.', 'Hold your phone sideways like a steering wheel.',
    'Tiens ton téléphone à l’horizontale comme un volant.', 'Tieni il telefono in orizzontale come un volante.',
    'Sujeta el móvil en horizontal, como un volante.',
  ],
  pulled: ['Gezogen!', 'Pulled!', 'Tiré !', 'Tirato!', '¡Tirón!'],
  yank: [
    'Ganz ruhig halten. Dann das Handy ruckartig hochreissen.', 'Hold still. Then jerk your phone upwards.',
    'Garde le téléphone immobile. Puis lève-le d’un coup sec.', 'Tieni fermo il telefono. Poi tiralo di scatto verso l’alto.',
    'Mantén el móvil quieto. Luego levántalo de golpe.',
  ],
  swipe: [
    'Finger ruhig auflegen. Dann schnell nach oben wischen.', 'Rest your finger here. Then swipe up quickly.',
    'Pose ton doigt sans bouger. Puis glisse vite vers le haut.', 'Appoggia il dito senza muoverlo. Poi scorri veloce verso l’alto.',
    'Apoya el dedo sin moverlo. Luego deslízalo rápido hacia arriba.',
  ],
  tray: [
    'Halte das Handy flach wie ein Tablett.', 'Hold your phone flat like a tray.',
    'Tiens ton téléphone à plat comme un plateau.', 'Tieni il telefono in piano come un vassoio.',
    'Sujeta el móvil en horizontal como una bandeja.',
  ],
  ball: [
    'Halte die Kugel mit dem Finger in der Mitte.', 'Use your finger to keep the ball in the middle.',
    'Garde la bille au centre avec ton doigt.', 'Tieni la pallina al centro con il dito.',
    'Mantén la bola en el centro con el dedo.',
  ],
  skatePhone: ['Handy', 'Phone', 'Téléphone', 'Telefono', 'Móvil'],
  skateFinger: ['Finger', 'Finger', 'Doigt', 'Dito', 'Dedo'],
  skateLeft: ['Links', 'Left', 'Gauche', 'Sinistra', 'Izquierda'],
  skateRight: ['Rechts', 'Right', 'Droite', 'Destra', 'Derecha'],
  skateFlat: ['Mitte', 'Centre', 'Centre', 'Centro', 'Centro'],
  skateWaiting: ['Warte …', 'Waiting…', 'Attente…', 'Attendi…', 'Espera…'],
  skateMissing: ['Kein Signal', 'No signal', 'Aucun signal', 'Nessun segnale', 'Sin señal'],
  skateReceived: ['TV bestätigt', 'TV confirmed', 'Reçu par la télé', 'Ricevuto dalla TV', 'Recibido en la tele'],
  balance: ['Hier ausgleichen', 'Balance here', 'Équilibre ici', 'Bilancia qui', 'Equilibra aquí'],
  chocolate: ['Halte die Schoggi in der Mitte', 'Keep the cocoa in the middle', 'Garde le chocolat au centre', 'Tieni la cioccolata al centro', 'Mantén el chocolate en el centro'],
  cup: [
    'Halte das Handy flach wie eine volle Tasse.', 'Hold your phone level like a full cup.',
    'Tiens ton téléphone à plat comme une tasse pleine.', 'Tieni il telefono in piano come una tazza piena.',
    'Mantén el móvil nivelado como una taza llena.',
  ],
  slosh: [
    'Ziehe unten dagegen, wenn sie schwappt.', 'When it sloshes, drag the pad below the other way.',
    'Si le chocolat bouge, glisse en bas dans le sens opposé.', 'Quando ondeggia, trascina il comando in basso in senso opposto.',
    'Cuando se mueva, arrastra el control de abajo en sentido contrario.',
  ],
} satisfies Record<string, Row>

export type Message = keyof typeof messages

export function languageOf(value: unknown): Language | undefined {
  if (typeof value !== 'string') return
  const base = value.toLowerCase().split(/[-_]/)[0]
  return languages.find((lang) => lang === base)
}

export function initialLanguage(): Language {
  const override = languageOf(new URLSearchParams(location.search).get('lang'))
  if (override) return override
  try {
    const saved = languageOf(localStorage.getItem('stube.lang'))
    if (saved) return saved
  } catch { /* Storage can be blocked in private mode. */ }
  return navigator.languages?.map(languageOf).find(Boolean) ?? languageOf(navigator.language) ?? 'de'
}

export function saveLanguage(lang: Language) {
  try {
    localStorage.setItem('stube.lang', lang)
  } catch { /* Keep using the in-memory choice. */ }
}

export function copyFor(lang: Language) {
  const index = languages.indexOf(lang)
  const locale = lang === 'de' ? 'de-CH' : lang
  const format = new Intl.NumberFormat(locale, { maximumFractionDigits: 6 })
  const decimal = format.formatToParts(1.1).find((part) => part.type === 'decimal')!.value
  const t = (key: Message, value?: string | number) => messages[key][index].replace('{}', () => String(value))
  const pointsLabel = (n: number) => t(Math.abs(n) === 1 || (lang === 'fr' && n === 0) ? 'point' : 'points')
  return { lang, locale, decimal, show: format.format, t, pointsLabel }
}
