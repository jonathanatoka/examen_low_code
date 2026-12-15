# Dossiers de test VulnScan

Logiciels FICTIFS pour démontrer l'application. Scannez le dossier
`Program Files (test)` : résultat attendu (16 logiciels reconnus, 10 failles).

| Dossier | Logiciel | Résultat attendu |
|---|---|---|
| AcmeEditor_1.0.0 | Acme Editor 1.0.0 | VULNÉRABLE, critique (versions 0 à 2.x) |
| AcmeEditor_2.0.0 | Acme Editor 2.0.0 | VULNÉRABLE, critique : mise à jour vers 3.0.0 |
| AcmeEditor_3.0.0 | Acme Editor 3.0.0 | identifié, sans faille (à partir de 3.0.0) |
| FastZip | FastZip 3.2.1 | identifié, sans faille |
| PixelView_4.1.0 | PixelView 4.1.0 | VULNÉRABLE, haute (`>=4.0 <4.2`) |
| PixelView_4.3.0 | PixelView 4.3.0 | identifié, sans faille |
| NetCorp/NetChat_1.8.2 | NetChat 1.8.2 | VULNÉRABLE, critique (liste `1.8.2, 1.8.3`) |
| NetCorp/NetChat_1.9.0 | NetChat 1.9.0 | identifié, sans faille |
| SafeVault_2.0.0 | SafeVault 2.0.0 | VULNÉRABLE, moyenne (`<2.1.0`) |
| SafeVault_2.1.0 | SafeVault 2.1.0 | identifié, sans faille |
| MediaBox_7.0.0 | MediaBox 7.0.0 | VULNÉRABLE, basse (`<7.5`) |
| DocReader_3.0.0 | DocReader 3.0.0 | identifié (empreinte SHA-256 vérifiée) |
| LegacyFTP_1.0.0 | LegacyFTP 1.0.0 | VULNÉRABLE, critique (`*` = toutes les versions) |
| CodeNote_2.2.0 | CodeNote 2.2.0 | VULNÉRABLE, 2 failles (haute + moyenne) |
| PDFTools_6.1.0 | PDFTools 6.1.0 | VULNÉRABLE, moyenne (`<6.2.0`) |
| PDFTools_6.2.0 | PDFTools 6.2.0 | identifié, sans faille |
| Unknown_Tool | (aucune signature) | non identifié |

Ne modifiez pas les fichiers de DocReader : sa signature contient une
empreinte SHA-256, et un seul octet changé suffit à la faire refuser.
