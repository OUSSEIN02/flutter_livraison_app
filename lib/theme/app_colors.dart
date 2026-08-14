// import 'package:flutter/material.dart';

// class AppColors {
//   static const orange = Color(0xffF26522);
//   static const orangeLight = Color(0xffFFF3EC);

//   static const black = Color(0xff202020);

//   static const grey = Color(0xff7D7D7D);

//   static const white = Colors.white;
// }


import 'package:flutter/material.dart';

class AppColors {
  static const orange = Color(0xffF26522);
  static const orangeLight = Color(0xffFFF3EC);
  static const stroke = Color(0xffEDEDF2);
  static const textSecondary = Color(0xff7D7D7D);

  static const black = Color(0xff202020);
  static const blackSoft = Color(0xff3E3E3E);

  static const grey = Color(0xff7D7D7D);
  static const greyLight = Color(0xffEDEDF2);

  static const white = Colors.white;
  static const bg = Color(0xFFF7F7FA);

  // Couleurs utilitaires pour statuts
  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
  static const blue = Color(0xFF2563EB);

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];
}