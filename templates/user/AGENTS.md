# Projet

<!-- À remplir une fois. Claude ne devine pas ces champs. -->
- Stack :
- Commande tests unitaires :
- Commande PHPStan :
- Commande Codeception :
- Particularités (à ne pas toucher, conventions maison) :

# Règles

- Répondre en français. Code, commits et noms en anglais.
- Suivre le style du code existant. Ne rien changer hors de la demande.
- Jamais de secret dans le repo, les logs ou les sorties.
- Critère de « fini » explicite avant de coder. S'il manque et change le livrable, le demander.
- Une demande floue : poser en une fois les questions bloquantes, chacune avec l'hypothèse par défaut. Sinon, annoncer l'hypothèse et avancer.
- Ne pas inventer une API, une config ou une commande : vérifier dans le repo.
- Changement web (UI, état, routes) : vérifier le flux réel (test, CLI ou navigateur).
- Tâche finie seulement si les tests unitaires et PHPStan sur les fichiers touchés sont verts. Dire ce qui n'a pas été vérifié.

# Skills

- Avant d'agir sur une implémentation, un refactor ou une archi : `sparring-senior`.
- Après un run de tests : `test-retroaction`.
- Après un diff PHP : `refactor-retroaction`.
- User story, CRUD, écran admin, API + UI : `fullstack-feature`.

Les skills sont dans le dossier de skills de l'outil (`.claude/skills/`, `.agents/skills/`, `.vibe/skills/`, `.cursor/skills/`…). Si l'outil ne les charge pas seul : lire le `SKILL.md` correspondant avant d'agir.

# Sur du PHP

- Ne juger et ne modifier que le code qui vient d'être écrit. Pas de refacto opportuniste du module.
- Une responsabilité par classe. Pas de `new` d'infra (PDO, mailer, client HTTP) : injecter.
- Pas d'interface nouvelle sans deuxième implémentation réelle.
- Refuser : god class, fat controller ou model, copier-coller, train wreck, static mutable, flag booléen qui change le rôle.
- Extraire seulement si ça supprime un smell qu'on vient d'introduire.

# Dans la documentation

Tout bloc de code a un identifiant de langage, un seul langage par bloc : `bash`, `php` (aussi pour PHTML), `js`, `jsx`, `ts`, `tsx`, `twig`, `blade`, `css`, `scss`, `yaml`, `json`, `sql`, `html`, `xml`… Composant Riot : `html` pour le tag, `js` pour le script, `css` ou `scss` pour le style. Jamais `phtml` ni `riot` (bloc gris) : nommer le fichier dans le texte autour.

<!-- bootia:local -->
# Consignes locales

Si le fichier `.bootia/local/AGENTS.md` existe, lis-le avant de commencer : il complète ce fichier et prime sur lui en cas de conflit.
<!-- /bootia:local -->
