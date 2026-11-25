import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import '../../models/profile_model.dart';
import 'login_screen.dart';
import '../buyer/home_screen.dart';
import '../seller/dashboard_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<ProfileModel?> _fetchUserProfile(String userId) async {
    try {
      final res = await SupabaseService.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (res != null) {
        return ProfileModel.fromJson(res);
      }
    } catch (e) {
      debugPrint('Error fetching profile: $e');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: SupabaseService.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = SupabaseService.client.auth.currentSession;
        if (session == null) {
          return const LoginScreen();
        }

        final user = session.user;
        return FutureBuilder<ProfileModel?>(
          future: _fetchUserProfile(user.id),
          builder: (context, profileSnap) {
            if (profileSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              );
            }

            final profile = profileSnap.data;
            if (profile != null && profile.isSeller) {
              return const SellerDashboardScreen();
            }
            return const BuyerHomeScreen();
          },
        );
      },
    );
  }
}
