// Generated from the Irrigation Department's Hydrological Annual 2019/20, Table 2
// "Main River Gauging Stations" (WGS 84, converted from degrees/minutes/seconds).
// Gauges that are not in that table (Mukunu Oya - Yaka Wewa, Deduru Oya - Moragaswewa)
// have no entry here, so they are never suggested as "near me"; they stay in the normal list.

class GeoPoint {
  final double lat;
  final double lon;
  const GeoPoint(this.lat, this.lon);
}

/// Gauge deviceKey -> location of the gauge.
const Map<String, GeoPoint> kGaugeLocations = {
  'kelani_ganga_nagalagam_street': GeoPoint(6.95972, 79.87694),
  'kelani_ganga_hanwella': GeoPoint(6.90944, 80.07944),
  'kelani_ganga_glencourse': GeoPoint(6.97444, 80.18278),
  'kelani_ganga_kithulgala': GeoPoint(6.99056, 80.41222),
  'gurugoda_oya_holombuwa': GeoPoint(7.18528, 80.26472),
  'seethawaka_ganga_deraniyagala': GeoPoint(6.92444, 80.33778),
  'kehelgamu_oya_norwood': GeoPoint(6.83944, 80.61167),
  'kalu_ganga_putupaula': GeoPoint(6.60167, 80.05722),
  'kalu_ganga_ellagawa': GeoPoint(6.73194, 80.21000),
  'kalu_ganga_rathnapura': GeoPoint(6.67833, 80.39417),
  'maguru_ganga_magura': GeoPoint(6.51361, 80.24333),
  'kuda_ganga_kalawellawa_millakanda': GeoPoint(6.63222, 80.18972),
  'gin_ganga_baddegama': GeoPoint(6.17583, 80.17417),
  'gin_ganga_thawalama': GeoPoint(6.34194, 80.33028),
  'nilwala_ganga_thalgahagoda': GeoPoint(6.01111, 80.52639),
  'nilwala_ganga_panadugama': GeoPoint(6.10833, 80.47778),
  'nilwala_ganga_pitabeddara': GeoPoint(6.21306, 80.47528),
  'urubokka_ganga_urawa': GeoPoint(6.23667, 80.57167),
  'walawe_ganga_moraketiya': GeoPoint(6.34528, 80.90139),
  'kirindi_oya_thanamalwila': GeoPoint(6.46833, 81.13417),
  'kirindi_oya_wellawaya': GeoPoint(6.70972, 81.11111),
  'kuda_oya_kuda_oya': GeoPoint(6.52472, 81.12333),
  'menik_ganga_katharagama': GeoPoint(6.41556, 81.33083),
  'kumbukkan_oya_nakkala': GeoPoint(6.89500, 81.29694),
  'heda_oya_siyambalanduwa': GeoPoint(6.90500, 81.54333),
  'maduru_oya_padiyathalawa': GeoPoint(7.38361, 81.19194),
  'mahaweli_ganga_weraganthota': GeoPoint(7.31667, 80.98833),
  'mahaweli_ganga_peradeniya': GeoPoint(7.26750, 80.60833),
  'mahaweli_ganga_nawalapitiya': GeoPoint(7.04750, 80.53444),
  'badulu_oya_thaldena': GeoPoint(7.09083, 81.04806),
  'yan_oya_horowpothana': GeoPoint(8.57750, 80.87861),
  'malwathu_oya_thanthirimale': GeoPoint(8.58722, 80.27528),
  'mee_oya_galgamuwa': GeoPoint(7.96861, 80.25944),
  'maha_oya_badalgama': GeoPoint(7.30000, 79.97972),
  'maha_oya_giriulla': GeoPoint(7.32500, 80.11472),
  'attanagalu_oya_dunamale': GeoPoint(7.11556, 80.08056),
};
