import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/reference_lists.dart';
import '../features/alerts/alerts_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/session_controller.dart';
import '../core/models/ticket_status.dart';
import '../features/customers/customer_edit_page.dart';
import '../features/customers/customer_page.dart';
import '../features/customers/customers_page.dart';
import '../features/handover/ready_page.dart';
import '../features/home/home_page.dart';
import '../features/journal/journal_page.dart';
import '../features/settings/more_page.dart';
import '../features/soficlef/pickup_wizard.dart';
import '../features/soficlef/return_wizard.dart';
import '../features/soficlef/shipment_page.dart';
import '../features/soficlef/shipments_page.dart';
import '../features/tickets/new_reception_page.dart';
import '../features/tickets/receipt_page.dart';
import '../features/tickets/reception_page.dart';
import '../features/tickets/ticket_page.dart';
import '../features/settings/account_page.dart';
import '../features/tickets/tickets_page.dart';
import '../features/users/user_form_page.dart';
import '../features/users/users_page.dart';
import 'shell.dart';

/// Route paths. Other code must use these, never string literals.
class Routes {
  Routes._();

  static const splash = '/splash';
  static const login = '/login';
  static const home = '/';
  static const tickets = '/tickets';
  static const ready = '/ready';
  static const more = '/more';
  static const receptionNew = '/reception/new';
  static const pickup = '/pickup';
  static const shipments = '/shipments';
  static const customers = '/customers';
  static const alerts = '/alerts';
  static const journal = '/journal';
  static const agents = '/users/agents';
  static const productRefs = '/users/refs';
  static const users = '/users';
  static const userNew = '/users/new';
  static const accountUsername = '/account/username';
  static const accountPassword = '/account/password';

  /// Order view.
  static String reception(String id) => '/reception/$id';

  /// Receipt and labels after saving a reception.
  static String receptionDone(String id) => '/reception/$id/done';
  static String ticket(String id) => '/ticket/$id';
  static String shipment(String bon) => '/shipment/$bon';
  static String returnFlow({String? bon}) =>
      bon == null ? '/return' : Uri(path: '/return', queryParameters: {'bon': bon}).toString();
  static String user(String uid) => '/users/$uid';
  static String customer(String id) => '/customers/$id';
  static String customerEdit(String id) => '/customers/$id/edit';

  /// Device list opened on one status.
  static String ticketsWith(DisplayStatus status) => '/tickets?status=${status.name}';

  /// Patterns used by go_router (contain parameters).
  static const receptionPattern = '/reception/:id';
  static const receptionDonePattern = '/reception/:id/done';
  static const ticketPattern = '/ticket/:id';
  static const shipmentPattern = '/shipment/:bon';
  static const returnPattern = '/return';
  static const userPattern = '/users/:uid';
}

DisplayStatus? _statusParam(GoRouterState s) {
  final name = s.uri.queryParameters['status'];
  for (final v in DisplayStatus.values) {
    if (v.name == name) return v;
  }
  return null;
}

bool _isAdminOnly(String location) => location == Routes.users || location.startsWith('${Routes.users}/');

/// Pure redirect logic. Returns the path to go to, or null to stay.
String? appRedirect(AsyncValue<Session> session, String location) {
  final s = session.value;
  if (s == null) {
    if (session.hasError) return location == Routes.login ? null : Routes.login;
    return location == Routes.splash ? null : Routes.splash;
  }
  final user = s.user;
  if (user == null) return location == Routes.login ? null : Routes.login;
  if (location == Routes.login || location == Routes.splash) return Routes.home;
  if (_isAdminOnly(location) && !user.isAdmin) return Routes.more;
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) => appRedirect(ref.read(sessionProvider), state.uri.path),
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginPage()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.home, builder: (_, _) => const HomePage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.tickets, builder: (_, s) => TicketsPage(initialStatus: _statusParam(s))),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.ready, builder: (_, _) => const ReadyPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.more, builder: (_, _) => const MorePage()),
          ]),
        ],
      ),
      GoRoute(path: Routes.receptionNew, builder: (_, _) => const NewReceptionPage()),
      GoRoute(
        path: Routes.receptionPattern,
        builder: (_, s) => ReceptionPage(receptionId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'done',
            builder: (_, s) => ReceiptPage(receptionId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: Routes.ticketPattern, builder: (_, s) => TicketPage(ticketId: s.pathParameters['id']!)),
      GoRoute(path: Routes.pickup, builder: (_, _) => const PickupWizard()),
      GoRoute(path: Routes.shipments, builder: (_, _) => const ShipmentsPage()),
      GoRoute(path: Routes.alerts, builder: (_, _) => const AlertsPage()),
      GoRoute(path: Routes.journal, builder: (_, _) => const JournalPage()),
      GoRoute(
        path: Routes.accountUsername,
        builder: (_, _) => const AccountPage(mode: AccountEdit.username),
      ),
      GoRoute(
        path: Routes.accountPassword,
        builder: (_, _) => const AccountPage(mode: AccountEdit.password),
      ),
      GoRoute(path: Routes.shipmentPattern, builder: (_, s) => ShipmentPage(bonNumber: s.pathParameters['bon']!)),
      GoRoute(
        path: Routes.returnPattern,
        builder: (_, s) => ReturnWizard(bonNumber: s.uri.queryParameters['bon']),
      ),
      GoRoute(
        path: Routes.customers,
        builder: (_, _) => const CustomersPage(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, s) => CustomerPage(customerId: s.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, s) => CustomerEditPage(customerId: s.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.users,
        builder: (_, _) => const UsersPage(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const UserFormPage()),
          // Admin-only (under /users, so the admin redirect covers them).
          GoRoute(path: 'agents', builder: (_, _) => const AgentsPage()),
          GoRoute(path: 'refs', builder: (_, _) => const ProductRefsPage()),
          GoRoute(path: ':uid', builder: (_, s) => UserFormPage(uid: s.pathParameters['uid'])),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
