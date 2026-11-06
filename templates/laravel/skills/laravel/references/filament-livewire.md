# Filament et Livewire selon la version

Les namespaces Filament changent beaucoup entre versions majeures. Copier les `use` d'une Resource existante. Ne jamais mélanger deux versions.

## Filament

| | v2 | v3 | v4 | v5 |
|---|---|---|---|---|
| Laravel | 8–10 | 10–12 | 11 et + | à vérifier |
| Livewire | 2 | 3 | 3 | 4 |
| Admin | un seul, `config/filament.php` | panels (`PanelProvider`) | panels | panels |

- **v2** : `form(Form $form)` avec `Filament\Resources\Form`, `table(Table $table)` avec `Filament\Resources\Table`. Pas de panels.
- **v3** : `Filament\Forms\Form`, `Filament\Tables\Table`. Actions dans `Filament\Tables\Actions\*` et `Filament\Actions\*`. Panels dans `app/Providers/Filament/`.
- **v4** : schémas unifiés. `form(Schema $schema): Schema` avec `Filament\Schemas\Schema`. Mises en page (`Section`, `Grid`, `Tabs`) dans `Filament\Schemas\Components`. Actions unifiées dans `Filament\Actions\*`. Resources rangées par dossier (`Resources/Posts/PostResource.php`, `Schemas/`, `Tables/`).
- **v5** : s'appuie sur Livewire 4. Lire le guide d'upgrade et le code du repo avant d'écrire.

Générateur : `php artisan make:filament-resource` dans toutes les versions, mais les options varient. Lancer `--help` d'abord.

## Livewire

- **v2** : composants dans `App\Http\Livewire`. `wire:model` synchronise à chaque frappe. Événements avec `$this->emit()`.
- **v3** : composants dans `App\Livewire`. `wire:model` est différé (synchronisé à la prochaine action) ; `wire:model.live` pour le temps réel. Événements avec `$this->dispatch()`. Attributs `#[Validate]`, `#[Computed]`, `#[On]`. Alpine est inclus : ne pas le charger une seconde fois.
- **v4** : composants en un seul fichier possibles. Suivre le style du repo.
