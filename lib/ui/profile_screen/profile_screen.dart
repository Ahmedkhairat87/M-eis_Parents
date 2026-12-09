import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/data/api/api_client.dart';
import '../../core/data/repositories/parent_repository.dart';
import '../../core/providers/student_provider.dart';
import '../../core/managers/strings_manager.dart';
import '../widgets/app_drawer.dart';
import '../widgets/aurora/account_components.dart';
import '../widgets/aurora/aurora_components.dart';
import '../widgets/aurora/aurora_layout.dart';
import 'profile_editor.dart';
import 'widgets/profile_text_field.dart';
import 'widgets/profile_dropdown.dart';
import 'widgets/profile_card.dart';
import 'widgets/language_selection_section.dart';

class ProfileScreen extends StatefulWidget {
  static const routeName = '/ProfileScreen';
  final ParentRepository? parentRepository;
  const ProfileScreen({super.key, this.parentRepository});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final ParentRepository _repository;
  late final ProfileEditor _editor;
  late final StudentProvider _students;
  late final TabController _tabs;
  final _formKey = GlobalKey<FormState>();
  final _scrolls = List.generate(4, (_) => ScrollController());
  @override
  void initState() {
    super.initState();
    _repository = widget.parentRepository ?? ParentRepository(ApiClient());
    _editor = ProfileEditor(
      _repository,
      fixtureReadOnly: widget.parentRepository != null,
    )..addListener(_changed);
    _students = context.read<StudentProvider>()
      ..addListener(_editor.ownershipChanged);
    _tabs = TabController(length: 4, vsync: this);
    _editor.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _students.removeListener(_editor.ownershipChanged);
    _editor.removeListener(_changed);
    _editor.dispose();
    if (widget.parentRepository == null) _repository.dispose();
    _tabs.dispose();
    for (final s in _scrolls) {
      s.dispose();
    }
    super.dispose();
  }

  Widget _field(String id, String label, {bool enabled = true}) =>
      ProfileTextField(
        key: ValueKey(id),
        label: label,
        controller: _editor.fields[id]!,
        enabled: enabled,
        keyboardType: id.contains('email')
            ? TextInputType.emailAddress
            : id.contains('tel') || id.contains('mobile')
            ? TextInputType.phone
            : TextInputType.text,
        hint: id.endsWith('profession')
            ? AppStrings.noProfessionHint.tr()
            : null,
      );
  String _statusLabel(String value) {
    final found = _editor.statuses.where((s) => s.serNo?.toString() == value);
    final name = found.isEmpty ? value : found.first.parentStatus ?? value;
    final key = name.toLowerCase().replaceAll(' ', '_');
    final localized = key.tr();
    return localized == key ? name : localized;
  }

  Widget _domain(String who) {
    final raw = who == 'father' ? _editor.fatherDomain : _editor.motherDomain;
    final selected = raw == null ? null : _editor.domainValue(raw).toString();
    final labels = <String, String>{
      for (final d in _editor.domains.where((d) => d.serno != null))
        d.serno.toString():
            (context.locale.languageCode == 'ar'
                ? d.jobdomain ?? d.jobdomainEn
                : d.jobdomainEn ?? d.jobdomain) ??
            d.serno.toString(),
    };
    if (selected != null) labels.putIfAbsent(selected, () => raw.toString());
    return ProfileDropdown(
      key: ValueKey('${who}_domain'),
      label: AppStrings.areaOfWork.tr(),
      value: selected,
      items: labels.keys.toList(),
      labels: labels,
      onChanged: (value) => setState(() {
        final id = int.tryParse(value ?? '') ?? value;
        if (who == 'father') {
          _editor.fatherDomain = id;
        } else {
          _editor.motherDomain = id;
        }
      }),
    );
  }

  Widget _parent(String who) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AccountSection(
        title: who == 'father'
            ? AppStrings.father.tr()
            : AppStrings.mother.tr(),
        icon: Icons.person_outline,
        child: ProfileCard(
          children: [
            _field(
              '${who}_fullname',
              who == 'father'
                  ? AppStrings.fatherFirstNameLastName.tr()
                  : AppStrings.motherFirstNameLastName.tr(),
              enabled: false,
            ),
            _field('${who}_tuteur', AppStrings.tutorFirstNameLastName.tr()),
            _field('${who}_address', AppStrings.privateAddress.tr()),
          ],
        ),
      ),
      const SizedBox(height: 24),
      AccountSection(
        title: 'account.contact'.tr(),
        icon: Icons.contact_mail_outlined,
        child: ProfileCard(
          children: [
            _field('${who}_email', AppStrings.email.tr()),
            _field('${who}_hometel', AppStrings.homeTel.tr()),
            _field('${who}_mobile', AppStrings.cellular.tr()),
          ],
        ),
      ),
      const SizedBox(height: 24),
      AccountSection(
        title: AppStrings.areaOfWork.tr(),
        icon: Icons.work_outline,
        child: ProfileCard(
          children: [
            _domain(who),
            _field('${who}_profession', AppStrings.profession.tr()),
            _field('${who}_company', AppStrings.companyName.tr()),
            _field('${who}_workplace', AppStrings.workplace.tr()),
          ],
        ),
      ),
      const SizedBox(height: 24),
      AccountSection(
        title: 'account.education'.tr(),
        icon: Icons.school_outlined,
        child: ProfileCard(
          children: [
            _field('${who}_school', AppStrings.schoolReceivedEducation.tr()),
            _field('${who}_diplome', AppStrings.diploma.tr()),
            LanguageSelectionSection(
              key: ValueKey('${who}_languages'),
              label: AppStrings.masteredLanguages.tr(),
              languages: _editor.languages[who]!,
              otherController: _editor.fields['${who}_autreslang']!,
            ),
          ],
        ),
      ),
    ],
  );
  Widget _family() {
    final values = _editor.statuses
        .where((s) => s.serNo != null)
        .map((s) => s.serNo.toString())
        .toList();
    if (values.isEmpty) {
      values.addAll(
        [
          AppStrings.married,
          AppStrings.separated,
          AppStrings.divorced,
          AppStrings.deceasedFather,
          AppStrings.deceasedMother,
        ].map((key) => key.tr()),
      );
    }
    if (_editor.parentStatus != null &&
        !values.contains(_editor.parentStatus)) {
      values.add(_editor.parentStatus!);
    }
    return AccountSection(
      title: AppStrings.familySituation.tr(),
      icon: Icons.family_restroom,
      child: ProfileDropdown(
        key: const ValueKey('parent_status'),
        label: AppStrings.familySituation.tr(),
        value: _editor.parentStatus,
        items: values,
        labels: {for (final v in values) v: _statusLabel(v)},
        onChanged: (v) => setState(() => _editor.parentStatus = v),
      ),
    );
  }

  Widget _emergency() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AccountSection(
        title: 'account.father_contact'.tr(),
        icon: Icons.contact_phone_outlined,
        child: ProfileCard(
          children: [
            _field('father_email', AppStrings.email.tr()),
            _field('father_mobile', AppStrings.cellular.tr()),
          ],
        ),
      ),
      for (var i = 1; i <= 2; i++) ...[
        const SizedBox(height: 24),
        AccountSection(
          title: i == 1
              ? AppStrings.emergencyContact1.tr()
              : AppStrings.emergencyContact2.tr(),
          icon: Icons.emergency_outlined,
          child: ProfileCard(
            children: [
              _field('urgent_name$i', AppStrings.personName.tr()),
              _field('urgent_parentrelation$i', AppStrings.relation.tr()),
              _field('urgent_tel$i', AppStrings.homeTel.tr()),
              _field('urgent_mobile$i', AppStrings.mobileNumber.tr()),
            ],
          ),
        ),
      ],
    ],
  );
  Widget _content() {
    if (_editor.captured && !_editor.readable) {
      return AccountReading(
        child: AccountNotice('account.session_changed'.tr(), error: true),
      );
    }
    if (_editor.loading) {
      return Center(
        child: Semantics(
          label: 'account.loading'.tr(),
          child: const CircularProgressIndicator(),
        ),
      );
    }
    if (!_editor.readable) {
      return AccountReading(
        child: AccountNotice('account.session_changed'.tr(), error: true),
      );
    }
    if (_editor.failedLoad || _editor.empty) {
      return AccountReading(
        child: Column(
          children: [
            AccountNotice(
              (_editor.failedLoad
                      ? 'account.load_error'
                      : 'account.unavailable')
                  .tr(),
              error: _editor.failedLoad,
            ),
            TextButton(
              onPressed: _editor.load,
              child: Text(AppStrings.retry.tr()),
            ),
          ],
        ),
      );
    }
    final titles = [
      AppStrings.father,
      AppStrings.mother,
      AppStrings.familySituation,
      AppStrings.emergencyInfo,
    ];
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final title in titles) Tab(text: title.tr())],
        ),
        Expanded(
          child: Form(
            key: _formKey,
            child: TabBarView(
              controller: _tabs,
              children: [
                for (var i = 0; i < 4; i++)
                  _ProfilePane(
                    key: ValueKey(i),
                    controller: _scrolls[i],
                    maxWidth: i == 2 ? 560 : 1000,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AbsorbPointer(
                          absorbing: _editor.saving,
                          child: [
                            () => _parent('father'),
                            () => _parent('mother'),
                            _family,
                            _emergency,
                          ][i](),
                        ),
                        const SizedBox(height: 24),
                        if (_editor.results.isNotEmpty) ...[
                          AccountNotice(
                            (_editor.saving
                                    ? 'account.saving'
                                    : _editor.results.values.every((v) => v)
                                    ? AppStrings.profileSaved
                                    : 'account.partial')
                                .tr(),
                            error:
                                !_editor.saving &&
                                _editor.results.values.any((v) => !v),
                          ),
                          for (final e in _editor.results.entries)
                            Text(
                              '${('account.operation_${e.key}').tr()}: ${(e.value ? 'account.saved' : 'account.failed').tr()}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          const SizedBox(height: 12),
                        ],
                        AuroraButton(
                          label: 'account.save'.tr(),
                          busyLabel: 'account.saving'.tr(),
                          busy: _editor.saving,
                          onPressed: _editor.authenticated ? _save : null,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _save() {
    if (_formKey.currentState?.validate() ?? false) _editor.save();
  }

  @override
  Widget build(BuildContext context) => AccountFrame(
    title: AppStrings.familyProfile.tr(),
    drawer: const AppDrawer(),
    actions: [
      IconButton(
        tooltip: 'account.save'.tr(),
        onPressed:
            _editor.authenticated &&
                !_editor.loading &&
                !_editor.saving &&
                !_editor.empty &&
                !_editor.failedLoad
            ? _save
            : null,
        icon: const Icon(Icons.save_outlined),
      ),
    ],
    body: Builder(builder: (_) => _content()),
  );
}

class _ProfilePane extends StatefulWidget {
  const _ProfilePane({
    super.key,
    required this.controller,
    required this.maxWidth,
    required this.child,
  });
  final ScrollController controller;
  final double maxWidth;
  final Widget child;
  @override
  State<_ProfilePane> createState() => _ProfilePaneState();
}

class _ProfilePaneState extends State<_ProfilePane>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
      child: AuroraContentConstraints(
        maxWidth: widget.maxWidth,
        child: widget.child,
      ),
    );
  }
}
