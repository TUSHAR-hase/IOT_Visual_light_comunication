/// Counts verified receptions for one distance measurement.
/// The sent total comes from the transmitter, since the receiver can miss START.
class PacketDeliveryRun {
  const PacketDeliveryRun._({
    this.verified,
    this.totalSent,
    this.isRunning = false,
  });

  const PacketDeliveryRun.idle() : this._();
  const PacketDeliveryRun.started() : this._(verified: 0, isRunning: true);

  final int? verified;
  final int? totalSent;
  final bool isRunning;

  double? get deliveryRate =>
      totalSent == null ? null : 100 * verified! / totalSent!;

  PacketDeliveryRun recordVerified() => isRunning
      ? PacketDeliveryRun._(verified: verified! + 1, isRunning: true)
      : this;

  PacketDeliveryRun stop() =>
      isRunning ? PacketDeliveryRun._(verified: verified) : this;

  PacketDeliveryRun withTotalSent(int sent) {
    final received = verified;
    if (isRunning || received == null || sent < 1 || sent < received) {
      return this;
    }
    return PacketDeliveryRun._(verified: received, totalSent: sent);
  }
}
