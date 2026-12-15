# Architecture MVVM

- View : `lib/views/` et `lib/widgets/`
- ViewModel : `lib/viewmodels/`
- Model : `lib/models/`
- Acces aux donnees : `lib/data/datasources/`
- Repositories : `lib/data/repositories/`
- Services metier : `lib/services/`
- Configuration partagee : `lib/core/`

Flux d'enregistrement et de scan :
`ScanView` -> `ScanViewModel` -> `FolderRepository` -> `LocalDatabase`
puis `ScanViewModel` -> `FolderScannerService` -> `SignatureMatcherService`
-> `ScanRepository` -> SQLite -> `ResultsViewModel` -> `ResultsView`.

Un scan de structure n'est pas une preuve de vulnerabilite. La classification reste prudente.
