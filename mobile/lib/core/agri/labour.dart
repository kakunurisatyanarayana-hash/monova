import 'agri_model.dart';

/// Daily labour for a customer's field. Structure:
///   Customer -> labour group (a team) -> employees (workers in the team)
///   Customer -> field -> labour job (one job on that field) -> daily attendance and wages.
/// The daily attendance and wage rules are the same ones used for jobs (see agri_model.dart):
/// wages are optional, a day without a wage is Pending, and future dates are never recorded.

/// A named team of employees for one customer, for example "Ravi's team".
class LabourGroup {
  const LabourGroup({required this.id, required this.customerId, required this.name, this.employeeIds = const []});

  final String id;
  final String customerId;
  final String name;

  /// Employee ids (the workers saved for the farm).
  final List<String> employeeIds;

  LabourGroup withEmployees(List<String> ids) => LabourGroup(id: id, customerId: customerId, name: name, employeeIds: ids);
}

/// One labour job on one field. Its days, wages and history are kept in [job].
class LabourJob {
  const LabourJob({required this.id, required this.customerId, required this.fieldId, required this.groupId, required this.job});

  final String id;
  final String customerId;
  final String fieldId;

  /// The group that worked on this job (may be empty when the team was added person by person).
  final String groupId;
  final Job job;

  LabourJob withJob(Job next) => LabourJob(id: id, customerId: customerId, fieldId: fieldId, groupId: groupId, job: next);
}

/// Adds every employee of a group to the job. Employees already on the job are kept as they are.
Job addGroupToJob(Job job, LabourGroup group) {
  var next = job;
  for (final id in group.employeeIds) {
    next = addWorkerToJob(next, id);
  }
  return next;
}

/// The employees of a group who are not in the group any more, for display and checks.
List<String> groupMissing(LabourGroup group, Set<String> knownEmployeeIds) => [
      for (final id in group.employeeIds)
        if (!knownEmployeeIds.contains(id)) id,
    ];
