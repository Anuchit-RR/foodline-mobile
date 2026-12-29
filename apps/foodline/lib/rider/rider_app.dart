import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import 'data/models.dart';
import 'data/rider_repository.dart';
import 'features/login_page.dart';
import 'features/rider_shell.dart';

class RiderApp extends StatelessWidget {
  const RiderApp({super.key, required this.api, required this.push});

  final ApiClient api;
  final PushService push;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: RiderRepository(api)),
        RepositoryProvider.value(value: push),
      ],
      child: BlocProvider(
        create: (_) => AuthBloc<Rider>(
          api: api,
          app: 'rider',
          loginPath: '/api/rider-app/login',
          profilePath: '/api/rider-app/me',
          parseUser: Rider.fromJson,
          onSignedIn: push.register,
          beforeSignOut: push.unregister,
        )..add(AuthStarted()),
        child: LookBuilder(
          builder: (look) => MaterialApp(
            title: 'Foodline',
            theme: foodlineTheme(Brightness.light, look),
            darkTheme: foodlineTheme(Brightness.dark, look),
            themeMode: look.mode,
            builder: lookTextSize(look),
            home: AuthGate<Rider>(
              login: (context, state) => LoginPage(state: state),
              home: (context, rider) => RiderShell(rider: rider),
            ),
          ),
        ),
      ),
    );
  }
}
