import 'package:flutter/material.dart';
import 'package:sfmc_core/sfmc_core.dart';
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';

class RegistrationTab extends StatefulWidget {
  final bool coreReady;
  final bool mcReady;

  const RegistrationTab({
    super.key,
    required this.coreReady,
    required this.mcReady,
  });

  @override
  State<RegistrationTab> createState() => _RegistrationTabState();
}

class _RegistrationTabState extends State<RegistrationTab> {
  final _profileIdController = TextEditingController();
  final _attrKeyController = TextEditingController();
  final _attrValueController = TextEditingController();
  final _tagController = TextEditingController();
  final _partyNameController = TextEditingController();
  final _partyNumberController = TextEditingController();
  final _partyTypeController = TextEditingController();
  final _signedStringController = TextEditingController();

  String? _currentProfileId;
  String? _partyName;
  String? _partyNumber;
  String? _partyType;
  String? _currentSignedString;
  Map<String, String> _attributes = {};
  List<String> _tags = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRegistration();
  }

  Future<void> _loadRegistration() async {
    if (!widget.coreReady) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final profileId = await SFMCSdkModule.getProfileId();
    final attrs = await SFMCSdkModule.getAttributes();
    final partyName = await SFMCSdkModule.getPartyIdentificationName();
    final partyNumber = await SFMCSdkModule.getPartyIdentificationNumber();
    final partyType = await SFMCSdkModule.getPartyIdentificationType();
    List<String> tags = [];
    String? signedString;
    if (widget.mcReady) {
      final result = await MarketingCloudSdk.getTags();
      tags = List<String>.from(result ?? []);
      signedString = await MarketingCloudSdk.getSignedString();
    }
    setState(() {
      _currentProfileId = profileId;
      _attributes = Map<String, String>.from(attrs ?? {});
      _partyName = partyName;
      _partyNumber = partyNumber;
      _partyType = partyType;
      _tags = tags;
      _currentSignedString = signedString;
      _loading = false;
    });
  }

  Future<void> _setProfileId() async {
    final id = _profileIdController.text.trim();
    if (id.isEmpty) return;
    await SFMCSdkModule.setProfileId(id);
    _profileIdController.clear();
    await _loadRegistration();
  }

  Future<void> _setAttribute() async {
    final key = _attrKeyController.text.trim();
    final value = _attrValueController.text.trim();
    if (key.isEmpty || value.isEmpty) return;
    await SFMCSdkModule.setAttribute(key, value);
    _attrKeyController.clear();
    _attrValueController.clear();
    await _loadRegistration();
  }

  Future<void> _clearAllAttributes() async {
    await SFMCSdkModule.clearAllAttributes();
    await _loadRegistration();
  }

  Future<void> _setPartyIdentification() async {
    final name = _partyNameController.text.trim();
    final number = _partyNumberController.text.trim();
    final type = _partyTypeController.text.trim();
    await SFMCSdkModule.setPartyIdentificationName(name);
    await SFMCSdkModule.setPartyIdentificationNumber(number);
    await SFMCSdkModule.setPartyIdentificationType(type);
    _partyNameController.clear();
    _partyNumberController.clear();
    _partyTypeController.clear();
    await _loadRegistration();
  }

  Future<void> _addTag() async {
    final tag = _tagController.text.trim();
    if (tag.isEmpty) return;
    if (_tags.contains(tag)) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Tag "$tag" already exists')));
      }
      return;
    }
    await MarketingCloudSdk.addTag(tag);
    _tagController.clear();
    await _loadRegistration();
  }

  Future<void> _removeTag(String tag) async {
    await MarketingCloudSdk.removeTag(tag);
    await _loadRegistration();
  }

  Future<void> _setSignedString() async {
    final value = _signedStringController.text.trim();
    if (value.isEmpty) return;
    await MarketingCloudSdk.setSignedString(value);
    _signedStringController.clear();
    await _loadRegistration();
  }

  Future<void> _clearSignedString() async {
    await MarketingCloudSdk.setSignedString(null);
    await _loadRegistration();
  }

  @override
  void dispose() {
    _profileIdController.dispose();
    _attrKeyController.dispose();
    _attrValueController.dispose();
    _tagController.dispose();
    _partyNameController.dispose();
    _partyNumberController.dispose();
    _partyTypeController.dispose();
    _signedStringController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.coreReady) {
      return const Center(child: Text('Core SDK not initialized'));
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section('Profile', [
          ListTile(
            title: const Text('Current Profile ID'),
            subtitle: Text(_currentProfileId ?? 'Not set'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _profileIdController,
                    decoration: const InputDecoration(
                      labelText: 'Profile ID',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _setProfileId,
                  child: const Text('Set'),
                ),
              ],
            ),
          ),
        ]),
        if (widget.mcReady)
          _section('Signed String', [
            ListTile(
              title: const Text('Current Signed String'),
              subtitle: Text(_currentSignedString ?? 'Not set'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _signedStringController,
                      decoration: const InputDecoration(
                        labelText: 'Signed String (JWT)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _setSignedString,
                    child: const Text('Set'),
                  ),
                ],
              ),
            ),
            if (_currentSignedString != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: OutlinedButton(
                  onPressed: _clearSignedString,
                  child: const Text('Clear'),
                ),
              ),
          ]),
        _section('Party Identification', [
          ListTile(
            title: const Text('Name'),
            subtitle: Text(_partyName ?? 'Not set'),
          ),
          ListTile(
            title: const Text('Number'),
            subtitle: Text(_partyNumber ?? 'Not set'),
          ),
          ListTile(
            title: const Text('Type'),
            subtitle: Text(_partyType ?? 'Not set'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                TextField(
                  controller: _partyNameController,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _partyNumberController,
                  decoration: const InputDecoration(
                    labelText: 'Number',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _partyTypeController,
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _setPartyIdentification,
                  child: const Text('Set Party ID'),
                ),
              ],
            ),
          ),
        ]),
        _section('Attributes', [
          if (_attributes.isEmpty)
            const ListTile(title: Text('No attributes set'))
          else
            ..._attributes.entries.map(
              (e) => ListTile(
                title: Text(e.key),
                subtitle: Text(e.value),
                trailing: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () async {
                    await SFMCSdkModule.clearAttribute(e.key);
                    await _loadRegistration();
                  },
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _attrKeyController,
                    decoration: const InputDecoration(
                      labelText: 'Key',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _attrValueController,
                    decoration: const InputDecoration(
                      labelText: 'Value',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _setAttribute,
                  child: const Text('Add'),
                ),
              ],
            ),
          ),
          if (_attributes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: OutlinedButton(
                onPressed: _clearAllAttributes,
                child: const Text('Clear All'),
              ),
            ),
        ]),
        _section('Tags', [
          if (_tags.isEmpty)
            const ListTile(title: Text('No tags'))
          else
            ..._tags.map(
              (tag) => ListTile(
                title: Text(tag),
                trailing: IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: widget.mcReady ? () => _removeTag(tag) : null,
                ),
              ),
            ),
          if (widget.mcReady)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tagController,
                      decoration: const InputDecoration(
                        labelText: 'Tag',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _addTag, child: const Text('Add')),
                ],
              ),
            ),
        ]),
      ],
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        Card(child: Column(children: children)),
      ],
    );
  }
}
