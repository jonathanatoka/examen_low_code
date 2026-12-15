import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/generator_viewmodel.dart';
import '../../widgets/app_header.dart';

class GeneratorView extends StatefulWidget {
  const GeneratorView({super.key});

  @override
  State<GeneratorView> createState() => _GeneratorViewState();
}

class _GeneratorViewState extends State<GeneratorView> {
  final _name = TextEditingController();
  final _version = TextEditingController();
  final _problem = TextEditingController();
  final _affectedFrom = TextEditingController();
  final _affectedTo = TextEditingController();
  final _safeFrom = TextEditingController();
  final _safeTo = TextEditingController();
  final _vendor = TextEditingController();
  final _packageId = TextEditingController();
  final _cpe = TextEditingController();

  String _folder = '';
  String _autoName = '';
  String _autoVersion = '';

  // Gravité en français pour l'utilisateur ; la valeur technique est associée.
  static const _severityChoices = {
    'critical': 'Critique',
    'high': 'Élevée',
    'medium': 'Moyenne',
    'low': 'Faible',
  };

  bool _dangerous = false;
  String _severity = 'high';
  bool _withHash = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _version,
      _problem,
      _affectedFrom,
      _affectedTo,
      _safeFrom,
      _safeTo,
      _vendor,
      _packageId,
      _cpe,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickFolder() async {
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Dossier du logiciel modèle',
    );
    if (path != null && mounted) {
      setState(() => _folder = path);
      _autoFill(path);
    }
  }

  /// Remplit nom et version à partir du dossier, sans écraser ce que
  /// l'utilisateur a tapé lui-même.
  void _autoFill(String path) {
    final suggestion = context.read<GeneratorViewModel>().suggestFromFolder(path);

    if (_name.text.isEmpty || _name.text == _autoName) {
      _name.text = suggestion.name;
    }
    if (_version.text.isEmpty || _version.text == _autoVersion) {
      _version.text = suggestion.version;
    }
    _autoName = suggestion.name;
    _autoVersion = suggestion.version;
  }

  Future<void> _create() {
    return context.read<GeneratorViewModel>().createFromForm(
          folder: _folder,
          name: _name.text,
          version: _version.text,
          vendor: _vendor.text,
          packageId: _packageId.text,
          cpe: _cpe.text,
          withHash: _withHash,
          dangerous: _dangerous,
          problem: _problem.text,
          severity: _severity,
          affectedFrom: _affectedFrom.text,
          affectedTo: _affectedTo.text,
          safeFrom: _safeFrom.text,
          safeTo: _safeTo.text,
        );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    double width = 260,
  }) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _stepTitle(String number, String text) {
    return Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: Theme.of(context).colorScheme.primary,
          child: Text(
            number,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ],
    );
  }

  Widget _explanation() {
    return Card(
      color: const Color(0xFFEFF6FF),
      child: const Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'À quoi sert une signature ?',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            SizedBox(height: 8),
            Text(
              'Une signature, c’est la « carte d’identité » d’un logiciel : la '
              'liste des fichiers et dossiers qu’il contient.\n\n'
              'Vous montrez ici un dossier modèle. L’application retient son '
              'contenu. Ensuite, quand vous scannez d’autres dossiers (écran '
              '« Scan »), elle les compare avec cette carte :\n'
              '• si elle retrouve le logiciel → il est « identifié » ;\n'
              '• si vous avez dit qu’il est dangereux → il est « vulnérable ».\n\n'
              'Quand vous créez une signature, elle est ajoutée directement '
              'dans la base en ligne (Supabase) puis récupérée dans '
              'l’application : rien à copier.\n\n'
              'Au scan, l’application lit la vraie version du logiciel scanné '
              '(fichier « version » ou nom du dossier) et la compare aux '
              'versions dangereuses que vous avez déclarées.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _dangerBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RadioListTile<bool>(
          contentPadding: EdgeInsets.zero,
          value: false,
          groupValue: _dangerous,
          onChanged: (v) => setState(() => _dangerous = v ?? false),
          title: const Text('Non, juste le reconnaître'),
          subtitle: const Text('Le logiciel sera affiché comme « identifié ».'),
        ),
        RadioListTile<bool>(
          contentPadding: EdgeInsets.zero,
          value: true,
          groupValue: _dangerous,
          onChanged: (v) => setState(() => _dangerous = v ?? true),
          title: const Text('Oui, une plage de versions est dangereuse'),
          subtitle: const Text(
            'Les versions de la plage seront « vulnérables », celles de la '
            'plage non vulnérable seront « sans vulnérabilité détectée ».',
          ),
        ),
        if (_dangerous)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _field(
                  _problem,
                  'Quel est le problème ?',
                  hint: 'ex. Faille d’exécution de code à distance',
                  width: 420,
                ),
                SizedBox(
                  width: 260,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Gravité',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _severity,
                        isDense: true,
                        isExpanded: true,
                        items: [
                          for (final e in _severityChoices.entries)
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _severity = v);
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(
                  width: 560,
                  child: Text(
                    'Versions VULNÉRABLES',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                _field(
                  _affectedFrom,
                  'De la version',
                  hint: 'ex. 0.0 (vide = depuis toujours)',
                ),
                _field(
                  _affectedTo,
                  'À la version (incluse)',
                  hint: 'ex. 2.59 (vide = version du modèle)',
                ),
                const SizedBox(
                  width: 560,
                  child: Text(
                    'Versions NON VULNÉRABLES (conseillé : l’application '
                    'proposera la mise à jour vers cette plage)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                _field(
                  _safeFrom,
                  'De la version',
                  hint: 'ex. 3.0.0',
                ),
                _field(
                  _safeTo,
                  'À la version (incluse)',
                  hint: 'ex. 4 (vide = sans limite)',
                ),
                const SizedBox(
                  width: 560,
                  child: Text(
                    'Exemple : vulnérables de 0.0 à 2.59, non vulnérables de '
                    '3.0.0 à 4. « 4 » contient toutes les versions 4.x.x '
                    '(pas la 5.0). Les versions entre les deux plages '
                    '(2.60 à 2.99) sont aussi vulnérables. Un logiciel '
                    'vulnérable se voit proposer la version non vulnérable '
                    'la plus proche (ici 3.0.0).',
                    style: TextStyle(color: Colors.black54),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _result(GeneratorViewModel vm) {
    final items = vm.items;
    final shown = items.take(12).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (vm.localMessage != null)
              Text(
                '${vm.localSuccess ? '✔ ' : '⚠ '}${vm.localMessage!}',
                style: TextStyle(
                  color: vm.localSuccess ? Colors.green.shade800 : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 10),
            Text(vm.summary ?? ''),
            const SizedBox(height: 10),
            const Text(
              'Ce que la signature contient :',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            for (final item in shown)
              Text('${item.isDirectory ? '📁' : '📄'}  ${item.path}'),
            if (items.length > shown.length)
              Text('… et ${items.length - shown.length} autres éléments'),
            if (!vm.localSuccess && vm.localMessage != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: vm.isBusy ? null : vm.addToLocal,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer l’ajout local'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GeneratorViewModel>();

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const AppHeader(
            title: 'Créer une signature',
            subtitle: 'Apprenez à l’application à reconnaître un logiciel',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: _explanation(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _stepTitle('1', 'Montrez le dossier du logiciel modèle'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: vm.isBusy ? null : _pickFolder,
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Choisir le dossier'),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _folder.isEmpty ? 'Aucun dossier choisi' : _folder,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choisissez le dossier d’installation du logiciel '
                      '(pas un dossier système comme C:\\Windows).',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 22),
                    _stepTitle('2', 'Confirmez le nom et la version du modèle'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _field(_name, 'Nom du logiciel'),
                        _field(_version, 'Version', hint: 'ex. 1.0.0'),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _stepTitle('3', 'Certaines versions sont-elles dangereuses ?'),
                    const SizedBox(height: 6),
                    _dangerBlock(),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Réglages avancés (inutile en général)'),
                      childrenPadding: const EdgeInsets.only(bottom: 12),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _field(_vendor, 'Éditeur'),
                              _field(
                                _packageId,
                                'Identifiant interne',
                                hint: 'déduit du nom si vide',
                              ),
                              _field(
                                _cpe,
                                'Identifiant normalisé (CPE)',
                                hint: 'cpe:2.3:a:éditeur:produit (auto si vide)',
                                width: 420,
                              ),
                            ],
                          ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _withHash,
                          onChanged: (v) =>
                              setState(() => _withHash = v ?? false),
                          title: const Text('Vérification renforcée des fichiers'),
                          subtitle: const Text(
                            'Enregistre l’empreinte SHA-256 des fichiers : la version du '
                            'logiciel scanné est alors prouvée, mais le dossier '
                            'scanné doit contenir exactement les mêmes fichiers.',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: vm.isBusy ? null : _create,
                      icon: vm.isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('Créer la signature'),
                    ),
                    if (vm.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        vm.errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (vm.hasResult)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
              child: _result(vm),
            ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}
