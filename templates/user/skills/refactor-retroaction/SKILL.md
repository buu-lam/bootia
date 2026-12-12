---
name: refactor-retroaction
description: Revue SOLID et anti-patterns du diff PHP qui vient d'être écrit. Utiliser après avoir écrit ou modifié du PHP, avant de clôturer une feature, ou quand l'utilisateur demande une revue ou un refactor.
---

# Rétroaction refactor

Toujours signaler. Ne modifier que le code qui vient d'être écrit, sauf refactor demandé. Interdit : grand ménage, interface « au cas où », renommage cosmétique.

## SOLID (preuve `fichier:ligne`)

| | Question | Échec typique |
|---|---|---|
| **S** | Une seule raison de changer ? | Controller ou model qui mélange règle, I/O et mapping |
| **O** | Extensible sans toucher au switch ? | `if/elseif` sur un type qui gonfle |
| **L** | Sous-type substituable ? | Override qui casse le contrat parent |
| **I** | Interface minimale pour l'appelant ? | Contrat de 15 méthodes, 1 implémentation |
| **D** | Dépend d'une abstraction existante ? | `new` PDO, mailer, client HTTP |

## Anti-patterns

God class, fat controller ou model, copier-coller (extraire à la 3ᵉ occurrence), feature envy, train wreck `$a->b()->c()`, shotgun surgery, golden hammer (service ou interface pour 8 lignes), singleton caché, static mutable, code mort commenté, flag booléen qui change le rôle.

Utiliser les primitives déjà présentes dans le repo (Form Request, voter, service DI, composant d'écran du projet…) plutôt qu'en créer.

## Compte-rendu

```text
SOLID  : S/O/L/I/D  OK|échec  <fichier:ligne>
Anti   : <nom> → <où> → <correctif minimal | signalé, hors périmètre>
Action : appliqué | reporté
```

Si le refactor touche du comportement : relancer les tests puis `test-retroaction`.

## Ajouts du projet

Si le fichier `.bootia/local/skills/refactor-retroaction.md` existe, lis-le avant de commencer : il complète cette skill et prime sur elle en cas de conflit.
