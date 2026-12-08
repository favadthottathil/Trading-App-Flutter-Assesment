import 'package:equatable/equatable.dart';

class Wallet extends Equatable {
  const Wallet({
    required this.balancePaise,
  });

  final int balancePaise;

  Wallet copyWith({
    int? balancePaise,
  }) {
    return Wallet(
      balancePaise: balancePaise ?? this.balancePaise,
    );
  }

  @override
  List<Object?> get props => <Object?>[balancePaise];
}
