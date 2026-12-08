/// Parses hours, minutes, and seconds into total seconds for a manual PR.
double parseRecordTime(
  String minutes,
  String seconds, {
  String hours = '0',
}) {
  final hourText = hours.trim();
  final hourValue = hourText.isEmpty ? 0 : int.tryParse(hourText);
  final minuteValue = int.tryParse(minutes.trim());
  final secondValue = int.tryParse(seconds.trim());

  if (hourValue == null ||
      hourValue < 0 ||
      minuteValue == null ||
      minuteValue < 0 ||
      minuteValue >= 60 ||
      secondValue == null ||
      secondValue < 0 ||
      secondValue >= 60 ||
      (hourValue == 0 && minuteValue == 0 && secondValue == 0)) {
    throw const FormatException(
      'Enter a positive time with minutes and seconds from 0 to 59.',
    );
  }
  return (hourValue * 3600 + minuteValue * 60 + secondValue).toDouble();
}
