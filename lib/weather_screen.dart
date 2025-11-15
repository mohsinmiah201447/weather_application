import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  final _searchCtr = TextEditingController(text: "Dhaka");
  bool _loading = false;
  String? _error;
  String? _resolvedCity;

  //current value
  double? _temp;
  double? _windKph;
  int? _wCode;
  String? _wText;

  double? _high, _low;

  List<_Hourly> _hourly = [];
  List<_Daily> _daily = [];

  //...............network1.............
  Future<({String? city, double? lat, double? lon})> geoLocation(
    String city,
  ) async {
    try {
      final url = Uri.parse(
        "https://geocoding-api.open-meteo.com/v1/search?name=$city&count=1&format=json",
      );

      final res = await http.get(url);
      print("Response: ${res.body}");
      if (res.statusCode != 200) {
        throw Exception("Geocoding failed ${res.statusCode}");
      }

      final deData = jsonDecode(res.body) as Map<String, dynamic>;

      final result = (deData["results"] as List?) ?? [];
      if (result.isEmpty) {
        throw Exception("City is not found");
      }

      final m = result.first as Map<String, dynamic>;
      final lat = (m['latitude'] as num).toDouble();
      final lon = (m['longitude'] as num).toDouble();
      final name = "${m['name']} ${m['country']}";

      print("Lat: $lat, Lon: $lon, Name: $name");
      return (city: name, lat: lat, lon: lon);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  //https://api.open-meteo.com/v1/forecast?latitude=52.52&longitude=13.41&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset&hourly=temperature_2m,weather_code,wind_speed_10m&current=temperature_2m,weather_code,wind_speed_10m&timezone=auto

  //..........network2............
  Future<void> _fetch(String city) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final getGeoData = await geoLocation(city);

      final url = Uri.parse(
        "https://api.open-meteo.com/v1/forecast?"
        "latitude=${getGeoData.lat}&longitude=${getGeoData.lon}"
        "&daily=temperature_2m_max,"
        "temperature_2m_min,sunrise,"
        "sunset&hourly=temperature_2m,"
        "weather_code,"
        "wind_speed_10m&current=temperature_2m,"
        "weather_code,wind_speed_10m&timezone=auto",
      );

      final res = await http.get(url);
      print("get weather data: ${res.body}");
      if (res.statusCode != 200)
        throw Exception("Weather failed: ${res.statusCode}");
      final deData = jsonDecode(res.body) as Map<String, dynamic>;
      final current = deData['current'] as Map<String, dynamic>;

      //current
      final tempC = (current['temperature_2m'] as num).toDouble();
      final windKph = (current['wind_speed_10m'] as num).toDouble();
      final wCode = (current['weather_code'] as num).toInt();
      final wText = (current['weather_code'] as num).toString();

      //current
      final hourly = (deData['hourly'] as Map<String, dynamic>);
      final hTimes = List<String>.from(hourly['time'] as List);
      final hTemps = List<num>.from(hourly['temperature_2m'] as List);
      final hCodes = List<num>.from(hourly['weather_code'] as List);

      final outHourly = <_Hourly>[];
      for (var i = 0; i < hTimes.length; i++) {
        outHourly.add(
          _Hourly(
            DateTime.parse(hTimes[i]),
            (hTemps[i]).toDouble(),
            (hCodes[i]).toInt(),
          ),
        );
      }

      setState(() {
        _resolvedCity = getGeoData.city;
        _temp = tempC;
        _wCode = wCode;
        _wText = _codeToText(wCode);
        _hourly = outHourly;
        _windKph = windKph;
      });
    } catch (e) {
      throw Exception(e.toString());
    } finally {
      setState(() {});
    }
  }

  String _codeToText(int? c) {
    if (c == 0) return "Clear sky";
    if ([1, 2, 3].contains(c)) return "Mainly clear";
    if ([45, 48].contains(c)) return "Fog";
    if ([51, 53, 55, 56, 57].contains(c)) return "Drizzle";
    if ([61, 63, 65, 66, 67].contains(c)) return "Rain";
    if ([71, 73, 75, 77].contains(c)) return "Snow";
    if ([80, 81, 82].contains(c)) return "Rain Showers";
    if ([85, 86].contains(c)) return "Snow Showers";
    if (c == 95) return "ThunderStorms";
    if (c == 96) return "Hail";
    return "Cloudy";
  }

  IconData _codeToIcon(int? c) {
    if (c == 0) return Icons.sunny;
    if ([1, 2, 3].contains(c)) return Icons.cloud_outlined;
    if ([45, 48].contains(c)) return Icons.foggy;
    if ([51, 53, 55, 56, 57].contains(c)) return Icons.grain_sharp;
    if ([61, 63, 65, 66, 67].contains(c)) return Icons.water_drop;
    if ([71, 73, 75, 77].contains(c)) return Icons.snowing;
    if ([80, 81, 82].contains(c)) return Icons.cloudy_snowing;
    if ([85, 86].contains(c)) return Icons.snowing;
    if (c == 95) return Icons.thunderstorm;
    if (c == 96) return Icons.hail;
    return Icons.cloud;
  }

  @override
  void initState() {
    super.initState();
    _fetch("Dhaka");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: ()=>_fetch(_searchCtr.text),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.blue, Colors.blueAccent, Colors.white60],
            ),
          ),
          child: ListView(
            children: [
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      style: TextStyle(color: Colors.white),
                      controller: _searchCtr,
                      onSubmitted: (v) => _fetch(v),
                      decoration: InputDecoration(
                        labelText: "Enter city (e.g: Dhaka)",
                        labelStyle: TextStyle(color: Colors.white),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : () => _fetch(_searchCtr.text),
                    child: Text("Search"),
                  ),
                ],
              ),
        
              SizedBox(height: 15),
              if (_error != null)
                Text(_error!, style: TextStyle(color: Colors.red)),
        
              const SizedBox(height: 10),
              Column(
                children: [
                  Text(
                    "MY LOCATION IS: ",
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _resolvedCity ?? 'Bangladesh',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_temp != null) ...[
                Center(
                  child: Text(
                    "${_temp!.toStringAsFixed(0)} °C",
                    style: TextStyle(fontSize: 96,fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              if(_windKph !=null)
                Card(
                  elevation: 0,
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: Center(
                      child: Text(
                        "Sunny conditions likely today. Wind up to ${_windKph} km/h",
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ),
        
              const SizedBox(height: 10,),
              if(_hourly.isNotEmpty)
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _hourly.length,
                      itemBuilder: (_,__)=>const SizedBox(width: 12,), 
                      separatorBuilder: (_, i){
                      final h = _hourly[i];
                      final label = i == 0? "Now" : h.t.hour.toString();
                      return Card(
                        color: Colors.white,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(label, style: TextStyle(fontWeight: FontWeight.bold)),
                              Icon(_codeToIcon(h.code), size: 30),
                              Text("${h.temp.toStringAsFixed(0)}°C"),
                            ],
                          ),
                        ),
                      );
        
                      }
                  ),
                )
            ]
          ),
        ),
      ),
    );
  }
}

class _Hourly {
  final DateTime t;
  final double temp;
  final int code;

  _Hourly(this.t, this.temp, this.code);
}

class _Daily {
  final DateTime date;
  final double tMin, tMax;

  _Daily(this.date, this.tMax, this.tMin);
}
