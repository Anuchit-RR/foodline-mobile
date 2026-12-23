import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import 'blocs/alarm_bloc.dart';
import 'blocs/shop_bloc.dart';
import 'data/models.dart';
import 'data/store_repository.dart';
import 'features/home_shell.dart';
import 'features/login_page.dart';

class StoreApp extends StatelessWidget {
  const StoreApp({super.key, required this.api, required this.push, required this.prefs, this.alarm});

  final ApiClient api;
  final PushService push;
  final TokenStore prefs;
  final Alarm? alarm;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => StoreRepository(api)),
        RepositoryProvider.value(value: push),
      ],
      child: BlocProvider(
        create: (_) => AuthBloc<AdminUser>(
          api: api,
          app: 'store',
          loginPath: '/api/admin/login',
          profilePath: '/api/admin/me',
          parseUser: AdminUser.fromJson,
          onSignedIn: push.register,
          beforeSignOut: push.unregister,
        )..add(AuthStarted()),
        child: MaterialApp(
          title: 'Foodline ร้านค้า',
          theme: foodlineTheme(Brightness.light),
          darkTheme: foodlineTheme(Brightness.dark),
          // Above the navigator, so pages pushed on top can still use these.
          builder: (context, child) => BlocBuilder<AuthBloc<AdminUser>, AuthState<AdminUser>>(
            buildWhen: (a, b) => (a is SignedIn) != (b is SignedIn),
            builder: (context, state) {
              if (state is! SignedIn<AdminUser>) return child!;
              return MultiBlocProvider(
                providers: [
                  BlocProvider(create: (context) => ShopBloc(context.read<StoreRepository>(), prefs)..add(ShopsRequested())),
                  BlocProvider(create: (_) => AlarmBloc(alarm ?? Alarm())),
                ],
                child: child!,
              );
            },
          ),
          home: AuthGate<AdminUser>(
            login: (context, state) => LoginPage(state: state),
            home: (context, user) => HomeShell(user: user),
          ),
        ),
      ),
    );
  }
}
