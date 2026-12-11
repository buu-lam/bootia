# .bootia/local/

Personnalisations propres au projet, communes à tous les harness. bootia n'y touche jamais après la création de ce README : ne modifie pas les skills installées (`.claude/skills/`, `.agents/skills/`…) ni `AGENTS.md` pour ça, elles sont réécrites à chaque installation. Ce dossier est à commiter.

- `AGENTS.md` : consignes du projet qui complètent `AGENTS.md`.
- `skills/<nom-de-la-skill>.md` : ajouts à une skill précise. Ils priment sur la skill en cas de conflit.

Exemple, `skills/test-retroaction.md` :

```markdown
- Lancer les tests avec `make test`, pas avec `vendor/bin/phpunit`.
- Ignorer les échecs du groupe `@slow` en local.
```
