import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/you_use_case_import_gpx.dart';

typedef CreateYouBloc = YouBloc Function();

enum RecordsMode { bestEffort, manual }

typedef YouState = ({
  Set<int> selected,
  bool deleting,
  bool importing,
  int tabIndex,
  RecordsMode mode,
  String? error,
  String? importMessage,
});

sealed class YouEvent {
  const YouEvent();
}

final class ToggleActivitySelection extends YouEvent {
  const ToggleActivitySelection(this.id);
  final int id;
}

final class ClearActivitySelection extends YouEvent {
  const ClearActivitySelection();
}

final class DeleteSelectedActivities extends YouEvent {
  const DeleteSelectedActivities();
}

final class ChangeRecordsMode extends YouEvent {
  const ChangeRecordsMode(this.mode);
  final RecordsMode mode;
}

final class ChangeYouTab extends YouEvent {
  const ChangeYouTab(this.index);
  final int index;
}

final class ImportGpxActivitiesEvent extends YouEvent {
  const ImportGpxActivitiesEvent(this.paths);
  final List<String> paths;
}

class YouBloc extends Bloc<YouEvent, YouState> {
  YouBloc(Future<void> Function(Set<int>) delete, [this._importGpx])
    : super((
        selected: const {},
        deleting: false,
        importing: false,
        tabIndex: 0,
        mode: RecordsMode.bestEffort,
        error: null,
        importMessage: null,
      )) {
    on<YouEvent>((event, emit) async {
      if (event is ChangeRecordsMode) {
        emit((
          selected: state.selected,
          deleting: state.deleting,
          importing: state.importing,
          tabIndex: state.tabIndex,
          mode: event.mode,
          error: null,
          importMessage: null,
        ));
        return;
      }
      if (event is ChangeYouTab) {
        if (event.index == state.tabIndex) return;
        emit((
          selected: state.selected,
          deleting: state.deleting,
          importing: state.importing,
          tabIndex: event.index,
          mode: state.mode,
          error: null,
          importMessage: null,
        ));
        return;
      }
      if (state.deleting || state.importing) return;
      switch (event) {
        case ToggleActivitySelection(:final id):
          final selected = {...state.selected};
          if (!selected.add(id)) selected.remove(id);
          emit((
            selected: Set.unmodifiable(selected),
            deleting: false,
            importing: false,
            tabIndex: state.tabIndex,
            mode: state.mode,
            error: null,
            importMessage: null,
          ));
        case ClearActivitySelection():
          emit((
            selected: const {},
            deleting: false,
            importing: false,
            tabIndex: state.tabIndex,
            mode: state.mode,
            error: null,
            importMessage: null,
          ));
        case DeleteSelectedActivities():
          final selected = state.selected;
          if (selected.isEmpty) return;
          emit((
            selected: selected,
            deleting: true,
            importing: false,
            tabIndex: state.tabIndex,
            mode: state.mode,
            error: null,
            importMessage: null,
          ));
          try {
            await delete(selected);
            emit((
              selected: const {},
              deleting: false,
              importing: false,
              tabIndex: state.tabIndex,
              mode: state.mode,
              error: null,
              importMessage: null,
            ));
          } catch (_) {
            emit((
              selected: selected,
              deleting: false,
              importing: false,
              tabIndex: state.tabIndex,
              mode: state.mode,
              error: 'Could not delete activities.',
              importMessage: null,
            ));
          }
        case ImportGpxActivitiesEvent(:final paths):
          if (paths.isEmpty) return;
          emit((
            selected: state.selected,
            deleting: false,
            importing: true,
            tabIndex: state.tabIndex,
            mode: state.mode,
            error: null,
            importMessage: null,
          ));
          try {
            final importGpx = _importGpx;
            if (importGpx == null) {
              emit((
                selected: state.selected,
                deleting: false,
                importing: false,
                tabIndex: state.tabIndex,
                mode: state.mode,
                error: 'GPX import is not configured.',
                importMessage: null,
              ));
              return;
            }
            final result = await importGpx(paths);
            if (result.importedCount > 0) {
              final unit = result.importedCount == 1 ? 'activity' : 'activities';
              final message = result.failedFiles.isEmpty
                  ? 'Imported ${result.importedCount} GPX $unit.'
                  : 'Imported ${result.importedCount} GPX $unit; failed ${result.failedFiles.join(', ')}.';
              emit((
                selected: state.selected,
                deleting: false,
                importing: false,
                tabIndex: state.tabIndex,
                mode: state.mode,
                error: null,
                importMessage: message,
              ));
            } else {
              final errorText = result.failedFiles.isEmpty
                  ? 'No valid GPX activities found.'
                  : 'Could not import ${result.failedFiles.join(', ')}.';
              emit((
                selected: state.selected,
                deleting: false,
                importing: false,
                tabIndex: state.tabIndex,
                mode: state.mode,
                error: errorText,
                importMessage: null,
              ));
            }
          } catch (_) {
            emit((
              selected: state.selected,
              deleting: false,
              importing: false,
              tabIndex: state.tabIndex,
              mode: state.mode,
              error: 'Could not import GPX activities.',
              importMessage: null,
            ));
          }
        case ChangeRecordsMode() || ChangeYouTab():
          break;
      }
    });
  }

  final ImportGpxActivities? _importGpx;
}
