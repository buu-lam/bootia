# Équivalences de modèles par rôle, avec benchmarks de code

État au 11 décembre 2026. Équivalence **de rôle** dans le pipeline bootia, pas équivalence exacte : les classements bougent chaque mois.

## Benchmarks utilisés

- **SWE-Bench Pro** : référence principale. Vraies tâches de correction dans des dépôts, plus difficile et moins contaminé que Verified.
- **SWE-bench Verified** : donné à titre indicatif. Il est quasi saturé et Epoch AI l'a jugé « défectueux » en septembre 2026.
- Les scores viennent surtout des fiches des éditeurs, avec des réglages différents d'un éditeur à l'autre. Comparer à quelques points près n'a pas de sens.
- « n.t. » : score non trouvé pour ce modèle précis.

## Tableau

| Rôle dans bootia | Éditeur | Modèle | SWE-Bench Pro | SWE-bench Verified | Remarque |
|---|---|---|---|---|---|
| **Réflexion** (planner, tech lead) | Anthropic | Claude Opus 5.5 | **89,9 %** (fiche, sept. 2026) | n.t. (Opus 5 : 96 %) | |
| | OpenAI | GPT-6.2 Astra | n.t. | n.t. | modèle phare actuel d'OpenAI |
| | Alibaba | qwen4-max | n.t. | n.t. | sorti nov.-déc. 2026 ; Qwen3.7-Max : 60,6 % sur Pro |
| | DeepSeek | V4-Pro | **55,4 %** (fiche, avr. 2026) | 80,6 % (fiche) ; 77,6 % (Epoch AI) | poids ouverts |
| | Moonshot | Kimi K3.1 Pro | n.t. | n.t. | successeur de K3 (oct. 2026) ; Terminal-Bench 4.0 : 65,7 % |
| **Contrôle** (reviewer, senior dev) | Anthropic | Claude Sonnet 5.5 | **81,3 %** (fiche, sept. 2026) | n.t. (Sonnet 5 : 85,2 %) | |
| | OpenAI | GPT-6.2 Sol | n.t. | n.t. | |
| | Alibaba | qwen3.7-plus | **57,6 %** (fiche, juin 2026) | 77,7 % | |
| | DeepSeek | V4-Pro (même modèle) | 55,4 % | 80,6 % | pas de niveau intermédiaire |
| | Moonshot | — | — | — | pas de modèle intermédiaire ; K3.1 Pro Highspeed = même modèle, plus rapide |
| **Exécution** (tester, dev) | Anthropic | Claude Haiku 5.5 | **64,8 %** (fiche, oct. 2026) | n.t. | |
| | OpenAI | GPT-6 Luna | n.t. | n.t. | |
| | Alibaba | qwen3.8-flash | **62,5 %** (fiche, août 2026) | n.t. | |
| | DeepSeek | V4-Flash | **52,6 %** (fiche, avr. 2026) | 79,0 % | poids ouverts |
| | Moonshot | — | — | — | pas de petit modèle |
| **Local** (Ollama) | Alibaba | Qwen3-Coder-Next | 44,3 % (fiche, févr. 2026) | 70,6 % | scores du modèle complet ; perte faible en 8 bits, plus nette en 4 bits |

## Ce qu'on peut en retenir

- **Sur SWE-Bench Pro, le seul benchmark où presque tout le monde a un score**, Anthropic garde une avance nette à chaque niveau : Haiku 5.5 (64,8 %) dépasse les modèles phares de DeepSeek (55,4 %) et les Qwen publiés.
- **qwen3.8-flash** (62,5 %) est le concurrent le plus proche de Haiku, pour bien moins cher dans le Coding Plan d'Alibaba.
- **Verified ne départage plus** : DeepSeek V4-Flash y fait 79 %, plus que son grand frère V4-Pro chez Epoch AI. C'est le signe d'un benchmark saturé.
- **OpenAI et Kimi ne publient pas** de score SWE-Bench Pro pour leurs derniers modèles : impossible de les placer sur ce critère.

## Sources

- [SWE-Bench Pro : classement (Benchmark Almanac)](https://www.benchmarkalmanac.com/benchmarks/swe-bench-pro/)
- [SWE-bench Verified : classement (Benchmark Almanac)](https://www.benchmarkalmanac.com/benchmarks/swe-bench-verified/)
- [OpenAI : modèles](https://developers.openai.com/api/docs/models.md)
- [Alibaba Cloud : nouveaux modèles Qwen](https://www.alibabacloud.com/help/en/model-studio/newly-released-models)
- [Qwen3.7-Max sur SWE-Bench Pro](https://amitray.com/?p=29549)
- [DeepSeek V4 : annonce officielle](https://api-docs.deepseek.com/news/news260424)
- [Kimi K3.1 Pro : annonce officielle](https://kimi.com/en/blog/kimi-k3-1-pro)
