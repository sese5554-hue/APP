import 'package:dio/dio.dart';

import '../models/ingredient.dart';
import '../models/recipe.dart';
import 'auth_service.dart';

class ApiService {
  ApiService._()
      : _dio = Dio(
          BaseOptions(
            baseUrl: const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: baseUrl,
            ),
            connectTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = AuthService.instance.token;
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  static const String baseUrl = 'http://10.0.2.2:3000';
  static final ApiService instance = ApiService._();

  final Dio _dio;

  Future<List<Ingredient>> getIngredients(String storageType) async {
    final response = await _dio.get<List<dynamic>>(
      '/api/ingredients',
      queryParameters: {'userId': 1, 'storageType': storageType},
    );
    return _parseIngredients(response.data);
  }

  Future<List<Ingredient>> getAllIngredients() async {
    final groups = await Future.wait([
      getIngredients('FRIDGE'),
      getIngredients('FREEZER'),
      getIngredients('ROOM'),
    ]);
    return groups.expand((group) => group).toList()
      ..sort((first, second) => first.expireDate.compareTo(second.expireDate));
  }

  Future<List<Ingredient>> getConsumedHistory() async {
    final response = await _dio.get<List<dynamic>>('/api/ingredients/history');
    return _parseIngredients(response.data);
  }

  Future<Ingredient> addIngredient({
    required String name,
    required String storageType,
    required DateTime expireDate,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/ingredients',
      data: {
        'userId': 1,
        'name': name,
        'storageType': storageType,
        'expireDate': _formatDate(expireDate),
      },
    );
    return _parseIngredient(response.data);
  }

  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required String storageType,
    required DateTime expireDate,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/api/ingredients/$id',
      data: {
        'name': name,
        'storageType': storageType,
        'expireDate': _formatDate(expireDate),
      },
    );
    return _parseIngredient(response.data);
  }

  Future<void> deleteIngredient(int id) async {
    await _dio.delete<void>('/api/ingredients/$id');
  }

  Future<String?> findProductNameByBarcode(String barcode) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/products/barcode/${Uri.encodeComponent(barcode)}',
      );
      final name = response.data?['name'];
      if (name is! String || name.trim().isEmpty) return null;
      return name.trim();
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<String> consumeIngredient(int id) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/ingredients/$id/consume',
    );
    return response.data?['repurchaseUrl'] as String;
  }

  Future<List<Recipe>> recommendRecipes(String ingredient) async {
    final response = await _dio.get<List<dynamic>>(
      '/api/recipes/recommend',
      queryParameters: {'ingredient': ingredient},
    );
    return (response.data ?? [])
        .map((item) => Recipe.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }
}

Ingredient _parseIngredient(Map<String, dynamic>? data) {
  if (data == null) throw const FormatException('Missing ingredient response.');
  return Ingredient.fromJson(data);
}

List<Ingredient> _parseIngredients(List<dynamic>? data) {
  return (data ?? [])
      .map(
          (item) => Ingredient.fromJson(Map<String, dynamic>.from(item as Map)))
      .toList();
}

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
