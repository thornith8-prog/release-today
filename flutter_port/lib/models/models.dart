import 'dart:convert';

Map<String, dynamic>? asMap(Object? val) {
  if (val is Map<String, dynamic>) return val;
  if (val is Map) {
    return val.map((k, v) => MapEntry(k.toString(), v));
  }
  return null;
}

int? toInt(Object? val) {
  if (val is int) return val;
  if (val is num && val.isFinite) return val.truncate();
  if (val is String) return int.tryParse(val.trim());
  return null;
}

String? toStr(Object? val) {
  if (val == null) return null;
  return val.toString();
}

String? toSafeHttpUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null) return null;
  final scheme = parsed.scheme.toLowerCase();
  if (scheme != 'https' && scheme != 'http') return null;
  if (parsed.host.isEmpty || parsed.userInfo.isNotEmpty) return null;
  return parsed.toString();
}

class ArticleData {
  const ArticleData({
    this.id,
    this.source,
    this.url,
    this.title,
    this.summary,
    this.author,
    this.category,
    this.imageUrl = '',
    this.logoUrl,
    this.clicks,
    this.significanceScore,
    this.publishedAt,
    this.status,
  });

  final int? id;
  final String? source;
  final String? url;
  final String? title;
  final String? summary;
  final String? author;
  final String? category;
  final String imageUrl;
  final String? logoUrl;
  final int? clicks;
  final int? significanceScore;
  final String? publishedAt;
  final bool? status;

  factory ArticleData.fromJson(Object? raw) {
    final rawMap = asMap(raw) ?? const <String, dynamic>{};
    final json = asMap(rawMap['article']) ?? rawMap;
    return ArticleData(
      id: toInt(json['id'] ?? json['article_id'] ?? json['articleId']),
      source: toStr(json['source']),
      url: toStr(json['url']),
      title: toStr(json['title']),
      summary: toStr(json['summary']),
      author: toStr(json['author']),
      category: toStr(json['category']),
      imageUrl: toStr(json['image_url'] ?? json['imageUrl']) ?? '',
      logoUrl: toStr(json['logo_url'] ?? json['logoUrl']),
      clicks: toInt(json['clicks']),
      significanceScore:
          toInt(json['significance_score'] ?? json['significanceScore']),
      publishedAt: toStr(json['published_at'] ?? json['publishedAt']),
      status: json['status'] is bool ? json['status'] as bool : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'url': url,
        'title': title,
        'summary': summary,
        'author': author,
        'category': category,
        'image_url': imageUrl,
        'logo_url': logoUrl,
        'clicks': clicks,
        'significance_score': significanceScore,
        'published_at': publishedAt,
        'status': status,
      };
}

class ArticlesPagination {
  const ArticlesPagination({
    this.page,
    this.limit,
    this.total,
    this.totalPages,
    this.hasNext,
    this.hasPrev,
  });

  final int? page;
  final int? limit;
  final int? total;
  final int? totalPages;
  final bool? hasNext;
  final bool? hasPrev;

  factory ArticlesPagination.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawHasNext = json['has_next'] ?? json['hasNext'];
    final rawHasPrev = json['has_prev'] ?? json['hasPrev'];
    return ArticlesPagination(
      page: toInt(json['page']),
      limit: toInt(json['limit']),
      total: toInt(json['total']),
      totalPages: toInt(json['total_pages'] ?? json['totalPages']),
      hasNext: rawHasNext is bool ? rawHasNext : null,
      hasPrev: rawHasPrev is bool ? rawHasPrev : null,
    );
  }
}

class ArticlesResponse {
  const ArticlesResponse({
    this.code,
    this.status,
    this.message,
    required this.data,
    this.topicId,
    this.pagination,
  });

  final int? code;
  final String? status;
  final String? message;
  final List<ArticleData> data;
  final int? topicId;
  final ArticlesPagination? pagination;

  factory ArticlesResponse.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final nestedData = asMap(json['data']);
    final List<dynamic> rawList = json['data'] is List
        ? json['data'] as List
        : json['items'] is List
            ? json['items'] as List
            : (nestedData != null && nestedData['items'] is List)
                ? nestedData['items'] as List
                : raw is List
                    ? raw
                    : const [];
    final list = rawList.where((item) => asMap(item) != null).toList();
    final rawPagination = asMap(json['pagination']);
    final paginationSource = rawPagination ??
        ((json['page'] != null ||
                json['total'] != null ||
                json['total_pages'] != null ||
                json['totalPages'] != null ||
                json['has_next'] != null ||
                json['hasNext'] != null)
            ? json
            : null);
    return ArticlesResponse(
      code: toInt(json['code']),
      status: toStr(json['status']),
      message: toStr(json['message']),
      topicId: toInt(json['topicId'] ?? json['topic_id']),
      data: list.map(ArticleData.fromJson).toList(),
      pagination: paginationSource != null
          ? ArticlesPagination.fromJson(paginationSource)
          : null,
    );
  }
}

class PartnerItem {
  const PartnerItem({
    this.id,
    this.name,
    this.url,
    this.logoUrl,
    this.description,
    this.isActive,
    this.displayOrder,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String? name;
  final String? url;
  final String? logoUrl;
  final String? description;
  final bool? isActive;
  final int? displayOrder;
  final String? createdAt;
  final String? updatedAt;

  factory PartnerItem.fromJson(Object? raw) {
    final m = asMap(raw) ?? const <String, dynamic>{};
    return PartnerItem(
      id: toInt(m['id']),
      name: toStr(m['name']),
      url: toStr(m['url']),
      logoUrl: toStr(m['logo_url'] ?? m['logoUrl']),
      description: toStr(m['description']),
      isActive: m['is_active'] is bool
          ? m['is_active'] as bool
          : (m['isActive'] is bool ? m['isActive'] as bool : null),
      displayOrder: toInt(m['display_order'] ?? m['displayOrder']),
      createdAt: toStr(m['created_at'] ?? m['createdAt']),
      updatedAt: toStr(m['updated_at'] ?? m['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'logo_url': logoUrl,
        'description': description,
        'is_active': isActive,
        'display_order': displayOrder,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

class PartnerPageData {
  const PartnerPageData({
    this.total,
    this.page,
    this.limit,
    this.totalPages,
    required this.items,
  });

  final int? total;
  final int? page;
  final int? limit;
  final int? totalPages;
  final List<PartnerItem> items;
}

class PartnerResponse {
  const PartnerResponse({
    this.code,
    this.status,
    this.message,
    this.data,
  });

  final int? code;
  final String? status;
  final String? message;
  final PartnerPageData? data;

  factory PartnerResponse.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawData = asMap(json['data']);
    final rawItems =
        rawData != null && rawData['items'] is List ? rawData['items'] as List : const [];
    return PartnerResponse(
      code: toInt(json['code']),
      status: toStr(json['status']),
      message: toStr(json['message']),
      data: rawData == null
          ? null
          : PartnerPageData(
              total: toInt(rawData['total']),
              page: toInt(rawData['page']),
              limit: toInt(rawData['limit']),
              totalPages: toInt(rawData['total_pages'] ?? rawData['totalPages']),
              items: rawItems.map(PartnerItem.fromJson).toList(),
            ),
    );
  }
}

class TopicItem {
  const TopicItem({
    this.id,
    this.name,
    this.userId,
    this.description,
    this.entryCount,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String? name;
  final String? userId;
  final String? description;
  final int? entryCount;
  final String? createdAt;
  final String? updatedAt;

  String get displayLabel {
    final trimmed = name?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : 'Topic';
  }

  factory TopicItem.fromJson(Object? raw) {
    final m = asMap(raw) ?? const <String, dynamic>{};
    return TopicItem(
      id: toInt(m['id']),
      name: toStr(m['name']),
      userId: toStr(m['user_id'] ?? m['userId']),
      description: toStr(m['description']),
      entryCount: toInt(m['entry_count'] ?? m['entryCount']),
      createdAt: toStr(m['created_at'] ?? m['createdAt']),
      updatedAt: toStr(m['updated_at'] ?? m['updatedAt']),
    );
  }
}

class TopicsPageData {
  const TopicsPageData({this.total, required this.items});

  final int? total;
  final List<TopicItem> items;
}

class TopicsResponse {
  const TopicsResponse({
    this.code,
    this.status,
    this.message,
    this.data,
  });

  final int? code;
  final String? status;
  final String? message;
  final TopicsPageData? data;

  factory TopicsResponse.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawData = asMap(json['data']);
    final rawItems =
        rawData != null && rawData['items'] is List ? rawData['items'] as List : const [];
    return TopicsResponse(
      code: toInt(json['code']),
      status: toStr(json['status']),
      message: toStr(json['message']),
      data: rawData == null
          ? null
          : TopicsPageData(
              total: toInt(rawData['total']),
              items: rawItems.map(TopicItem.fromJson).toList(),
            ),
    );
  }
}

class TopicEntryItem {
  const TopicEntryItem({
    this.id,
    this.topicId,
    this.userId,
    this.prompt,
    required this.results,
    this.resultCount,
    this.createdAt,
  });

  final int? id;
  final int? topicId;
  final String? userId;
  final String? prompt;
  final List<ArticleData> results;
  final int? resultCount;
  final String? createdAt;
}

class TopicEntriesData {
  const TopicEntriesData({
    this.topicId,
    this.topicName,
    this.limit,
    this.offset,
    this.total,
    required this.items,
    required this.entries,
  });

  final int? topicId;
  final String? topicName;
  final int? limit;
  final int? offset;
  final int? total;
  final List<TopicEntryItem> items;
  final List<ArticleData> entries;
}

class TopicEntriesResponse {
  const TopicEntriesResponse({
    this.code,
    this.status,
    this.message,
    this.data,
  });

  final int? code;
  final String? status;
  final String? message;
  final TopicEntriesData? data;

  factory TopicEntriesResponse.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawData = asMap(json['data']);
    if (rawData == null) {
      return TopicEntriesResponse(
        code: toInt(json['code']),
        status: toStr(json['status']),
        message: toStr(json['message']),
      );
    }

    var topicId = toInt(rawData['topic_id'] ?? rawData['topicId']);
    var topicName = toStr(rawData['topic_name'] ?? rawData['topicName']);
    final items = <TopicEntryItem>[];
    final entries = <ArticleData>[];
    final seenKeys = <String>{};

    void addUniqueEntry(ArticleData article) {
      String? key;
      if (article.id != null) {
        key = 'id:${article.id}';
      } else if (article.url != null && article.url!.isNotEmpty) {
        key = 'url:${article.url}';
      }
      if (key != null && seenKeys.contains(key)) return;
      if (key != null) seenKeys.add(key);
      entries.add(article);
    }

    if (rawData['entries'] is List) {
      for (final v in rawData['entries'] as List) {
        if (asMap(v) != null) addUniqueEntry(ArticleData.fromJson(v));
      }
    }

    if (rawData['items'] is List) {
      for (final v in rawData['items'] as List) {
        final m = asMap(v);
        if (m == null) continue;
        var decodedResults = <Object?>[];
        if (m['results'] is List) {
          decodedResults = m['results'] as List<Object?>;
        } else if (m['results'] is String &&
            (m['results'] as String).trim().isNotEmpty) {
          try {
            final parsed = jsonDecode(m['results'] as String);
            if (parsed is List) decodedResults = parsed;
          } catch (_) {
            decodedResults = [];
          }
        }

        final results = decodedResults
            .where((r) => asMap(r) != null)
            .map(ArticleData.fromJson)
            .toList();

        final item = TopicEntryItem(
          id: toInt(m['id']),
          topicId: toInt(m['topic_id'] ?? m['topicId']),
          userId: toStr(m['user_id'] ?? m['userId']),
          prompt: toStr(m['prompt']),
          results: results,
          resultCount: toInt(m['result_count'] ?? m['resultCount']),
          createdAt: toStr(m['created_at'] ?? m['createdAt']),
        );
        items.add(item);

        if (results.isNotEmpty) {
          for (final article in results) {
            addUniqueEntry(article);
          }
        } else if (m['title'] != null || m['url'] != null) {
          addUniqueEntry(ArticleData.fromJson(m));
        }
      }
    }

    if (items.isNotEmpty) {
      topicId ??= items.first.topicId;
      topicName ??= items.first.prompt;
    }

    return TopicEntriesResponse(
      code: toInt(json['code']),
      status: toStr(json['status']),
      message: toStr(json['message']),
      data: TopicEntriesData(
        topicId: topicId,
        topicName: topicName,
        limit: toInt(rawData['limit']),
        offset: toInt(rawData['offset']),
        total: toInt(rawData['total']),
        items: items,
        entries: entries,
      ),
    );
  }
}

class ChatTurn {
  const ChatTurn({
    required this.id,
    required this.prompt,
    required this.timestamp,
    required this.articles,
    this.isLoading = false,
    this.error,
  });

  final String id;
  final String prompt;
  final String timestamp;
  final List<ArticleData> articles;
  final bool isLoading;
  final String? error;

  ChatTurn copyWith({
    String? id,
    String? prompt,
    String? timestamp,
    List<ArticleData>? articles,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ChatTurn(
      id: id ?? this.id,
      prompt: prompt ?? this.prompt,
      timestamp: timestamp ?? this.timestamp,
      articles: articles ?? this.articles,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SettingItem {
  const SettingItem({
    this.id,
    required this.slug,
    required this.title,
    required this.contentHtml,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String slug;
  final String title;
  final String contentHtml;
  final String? createdAt;
  final String? updatedAt;

  factory SettingItem.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    return SettingItem(
      id: toInt(json['id']),
      slug: toStr(json['slug']) ?? '',
      title: toStr(json['title']) ?? '',
      contentHtml:
          toStr(json['content_html'] ?? json['contentHtml'] ?? json['content']) ??
              '',
      createdAt: toStr(json['created_at'] ?? json['createdAt']),
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'title': title,
        'content_html': contentHtml,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

class AuthUserSummary {
  const AuthUserSummary({
    required this.userId,
    required this.username,
    this.email,
    required this.role,
    required this.isActive,
    required this.isVerified,
    this.mustChangePassword = false,
    this.firstName,
    this.lastName,
    this.avatarUrl,
  });

  final String userId;
  final String username;
  final String? email;
  final String role;
  final bool isActive;
  final bool isVerified;
  final bool mustChangePassword;
  final String? firstName;
  final String? lastName;
  final String? avatarUrl;

  String get displayName {
    final parts = [firstName, lastName]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isNotEmpty) return parts.join(' ');
    if (username.trim().isNotEmpty) return username.trim();
    if (email != null && email!.trim().isNotEmpty) {
      return email!.trim().split('@').first;
    }
    return 'User';
  }

  AuthUserSummary copyWith({
    String? userId,
    String? username,
    String? email,
    String? role,
    bool? isActive,
    bool? isVerified,
    bool? mustChangePassword,
    String? firstName,
    String? lastName,
    String? avatarUrl,
  }) {
    return AuthUserSummary(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      isVerified: isVerified ?? this.isVerified,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  factory AuthUserSummary.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawAvatar = toStr(json['avatar_url'] ?? json['avatarUrl']);
    final mustChangeRaw =
        json['must_change_password'] ?? json['mustChangePassword'];
    return AuthUserSummary(
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      username: toStr(json['username']) ?? '',
      email: toStr(json['email']),
      role: toStr(json['role']) ?? 'USER_ROLE',
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      isVerified:
          json['is_verified'] is bool ? json['is_verified'] as bool : false,
      mustChangePassword: mustChangeRaw is bool ? mustChangeRaw : false,
      firstName: toStr(json['first_name'] ?? json['firstName']),
      lastName: toStr(json['last_name'] ?? json['lastName']),
      avatarUrl: toSafeHttpUrl(rawAvatar),
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'username': username,
        'email': email,
        'role': role,
        'is_active': isActive,
        'is_verified': isVerified,
        'must_change_password': mustChangePassword,
        'first_name': firstName,
        'last_name': lastName,
        'avatar_url': avatarUrl,
      };
}

class AppUser {
  const AppUser({
    required this.name,
    required this.provider,
    this.userId,
    this.email,
    required this.isVerified,
    this.mustChangePassword = false,
    this.avatarUrl,
  });

  final String name;
  final String provider;
  final String? userId;
  final String? email;
  final bool isVerified;
  final bool mustChangePassword;
  final String? avatarUrl;

  AppUser copyWith({
    String? name,
    String? provider,
    String? userId,
    String? email,
    bool? isVerified,
    bool? mustChangePassword,
    String? avatarUrl,
  }) {
    return AppUser(
      name: name ?? this.name,
      provider: provider ?? this.provider,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      isVerified: isVerified ?? this.isVerified,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}

class UserProfile {
  const UserProfile({
    this.id,
    required this.userId,
    required this.username,
    required this.email,
    required this.role,
    required this.roles,
    required this.permissions,
    required this.canAccessAdminPortal,
    required this.isActive,
    required this.isVerified,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.bio,
    this.avatarUrl,
    this.preferences,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String userId;
  final String username;
  final String email;
  final String role;
  final List<String> roles;
  final List<String> permissions;
  final bool canAccessAdminPortal;
  final bool isActive;
  final bool isVerified;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final String? bio;
  final String? avatarUrl;
  final Map<String, dynamic>? preferences;
  final String? createdAt;
  final String? updatedAt;

  factory UserProfile.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    final roles = json['roles'] is List
        ? (json['roles'] as List).whereType<String>().toList()
        : <String>[];
    final permissions = json['permissions'] is List
        ? (json['permissions'] as List).whereType<String>().toList()
        : <String>[];
    final rawAvatar = toStr(json['avatar_url'] ?? json['avatarUrl']);

    return UserProfile(
      id: toInt(json['id']),
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      username: toStr(json['username']) ?? '',
      email: toStr(json['email']) ?? '',
      role: toStr(json['role']) ?? 'USER_ROLE',
      roles: roles,
      permissions: permissions,
      canAccessAdminPortal:
          (json['can_access_admin_portal'] ?? json['canAccessAdminPortal']) ==
              true,
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      isVerified:
          json['is_verified'] is bool ? json['is_verified'] as bool : false,
      firstName: toStr(json['first_name'] ?? json['firstName']),
      lastName: toStr(json['last_name'] ?? json['lastName']),
      phoneNumber: toStr(json['phone_number'] ?? json['phoneNumber']),
      bio: toStr(json['bio']),
      avatarUrl: toSafeHttpUrl(rawAvatar),
      preferences: asMap(json['preferences']),
      createdAt: toStr(json['created_at'] ?? json['createdAt']),
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'username': username,
        'email': email,
        'role': role,
        'roles': roles,
        'permissions': permissions,
        'can_access_admin_portal': canAccessAdminPortal,
        'is_active': isActive,
        'is_verified': isVerified,
        'first_name': firstName,
        'last_name': lastName,
        'phone_number': phoneNumber,
        'bio': bio,
        'avatar_url': avatarUrl,
        'preferences': preferences,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

class UserProfileUpdatePayload {
  const UserProfileUpdatePayload({
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.bio,
    this.avatarUrl,
    this.preferences,
  });

  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final String? bio;
  final String? avatarUrl;
  final Map<String, dynamic>? preferences;

  Map<String, dynamic> toJson() => {
        'first_name': firstName,
        'last_name': lastName,
        'phone_number': phoneNumber,
        'bio': bio,
        'avatar_url': avatarUrl,
        'preferences': preferences,
      };
}

class AuthTokenResult {
  const AuthTokenResult({
    required this.accessToken,
    this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
    required this.mustChangePassword,
    required this.user,
    required this.message,
  });

  final String accessToken;
  final String? refreshToken;
  final String tokenType;
  final int expiresIn;
  final bool mustChangePassword;
  final AuthUserSummary user;
  final String message;
}

class AuthMeResult {
  const AuthMeResult({
    required this.mustChangePassword,
    required this.user,
  });

  final bool mustChangePassword;
  final AuthUserSummary user;
}

class SetNewPasswordPayload {
  const SetNewPasswordPayload({
    required this.currentPassword,
    required this.newPassword,
    required this.confirmPassword,
  });

  final String currentPassword;
  final String newPassword;
  final String confirmPassword;

  Map<String, dynamic> toJson() => {
        'current_password': currentPassword,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      };
}

class AuthActionResult {
  const AuthActionResult({required this.message, this.user});

  final String message;
  final AuthUserSummary? user;
}

class ContactMessageCreatePayload {
  const ContactMessageCreatePayload({
    required this.username,
    required this.email,
    required this.title,
    required this.message,
  });

  final String username;
  final String email;
  final String title;
  final String message;

  Map<String, dynamic> toJson() => {
        'username': username.trim(),
        'email': email.trim(),
        'title': title.trim(),
        'message': message.trim(),
      };
}

class ContactMessageResult {
  const ContactMessageResult({
    this.id,
    required this.username,
    required this.email,
    required this.title,
    required this.message,
    required this.status,
    required this.emailSent,
    this.recipientEmail,
    this.createdAt,
    this.serverMessage,
  });

  final int? id;
  final String username;
  final String email;
  final String title;
  final String message;
  final String status;
  final bool emailSent;
  final String? recipientEmail;
  final String? createdAt;
  final String? serverMessage;

  factory ContactMessageResult.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    final topMessage = top['message'] is String ? (top['message'] as String).trim() : '';
    return ContactMessageResult(
      id: toInt(json['id']),
      username: toStr(json['username']) ?? '',
      email: toStr(json['email']) ?? '',
      title: toStr(json['title']) ?? '',
      message: toStr(json['message']) ?? '',
      status: toStr(json['status']) ?? 'received',
      emailSent: (json['email_sent'] ?? json['emailSent']) == true,
      recipientEmail: toStr(json['recipient_email'] ?? json['recipientEmail']),
      createdAt: toStr(json['created_at'] ?? json['createdAt']),
      serverMessage: nested != null && topMessage.isNotEmpty ? topMessage : null,
    );
  }
}

class PublicAdSlot {
  const PublicAdSlot({
    required this.id,
    required this.slotKey,
    required this.name,
    required this.placement,
    this.adUnitId,
    required this.adFormat,
    required this.adCode,
    required this.displayOrder,
  });

  final int id;
  final String slotKey;
  final String name;
  final String placement;
  final String? adUnitId;
  final String adFormat;
  final String adCode;
  final int displayOrder;

  factory PublicAdSlot.fromJson(Object? raw) {
    final json = asMap(raw) ?? const <String, dynamic>{};
    final rawUnitId = toStr(json['ad_unit_id'] ?? json['adUnitId'])?.trim();
    return PublicAdSlot(
      id: toInt(json['id']) ?? 0,
      slotKey: toStr(json['slot_key'] ?? json['slotKey'])?.trim() ?? '',
      name: toStr(json['name'])?.trim() ?? '',
      placement: toStr(json['placement'])?.trim() ?? '',
      adUnitId: rawUnitId != null && rawUnitId.isNotEmpty ? rawUnitId : null,
      adFormat:
          (toStr(json['ad_format'] ?? json['adFormat'])?.trim().isNotEmpty ?? false)
              ? toStr(json['ad_format'] ?? json['adFormat'])!.trim()
              : 'auto',
      adCode: toStr(json['ad_code'] ?? json['adCode']) ?? '',
      displayOrder: toInt(json['display_order'] ?? json['displayOrder']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slot_key': slotKey,
        'name': name,
        'placement': placement,
        'ad_unit_id': adUnitId,
        'ad_format': adFormat,
        'ad_code': adCode,
        'display_order': displayOrder,
      };
}

class PublicAdsConfig {
  const PublicAdsConfig({
    required this.adsEnabled,
    required this.globalAdsEnabled,
    required this.userAdsEnabled,
    required this.adminAdsDisabled,
    this.publisherId,
    required this.autoAdsEnabled,
    required this.headScriptCode,
    required this.slots,
  });

  final bool adsEnabled;
  final bool globalAdsEnabled;
  final bool userAdsEnabled;
  final bool adminAdsDisabled;
  final String? publisherId;
  final bool autoAdsEnabled;
  final String headScriptCode;
  final List<PublicAdSlot> slots;

  PublicAdsConfig copyWith({
    bool? adsEnabled,
    bool? globalAdsEnabled,
    bool? userAdsEnabled,
    bool? adminAdsDisabled,
    String? publisherId,
    bool? autoAdsEnabled,
    String? headScriptCode,
    List<PublicAdSlot>? slots,
  }) {
    return PublicAdsConfig(
      adsEnabled: adsEnabled ?? this.adsEnabled,
      globalAdsEnabled: globalAdsEnabled ?? this.globalAdsEnabled,
      userAdsEnabled: userAdsEnabled ?? this.userAdsEnabled,
      adminAdsDisabled: adminAdsDisabled ?? this.adminAdsDisabled,
      publisherId: publisherId ?? this.publisherId,
      autoAdsEnabled: autoAdsEnabled ?? this.autoAdsEnabled,
      headScriptCode: headScriptCode ?? this.headScriptCode,
      slots: slots ?? this.slots,
    );
  }

  factory PublicAdsConfig.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    final rawSlots = json['slots'] is List ? json['slots'] as List : const [];
    final rawPub = toStr(json['publisher_id'] ?? json['publisherId'])?.trim();
    final slots = rawSlots
        .where((item) => asMap(item) != null)
        .map(PublicAdSlot.fromJson)
        .toList()
      ..sort((a, b) {
        final cmp = a.displayOrder.compareTo(b.displayOrder);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });

    return PublicAdsConfig(
      adsEnabled: (json['ads_enabled'] ?? json['adsEnabled']) == true,
      globalAdsEnabled:
          (json['global_ads_enabled'] ?? json['globalAdsEnabled']) == true,
      userAdsEnabled:
          (json['user_ads_enabled'] ?? json['userAdsEnabled'] ?? true) == true,
      adminAdsDisabled:
          (json['admin_ads_disabled'] ?? json['adminAdsDisabled']) == true,
      publisherId: rawPub != null && rawPub.isNotEmpty ? rawPub : null,
      autoAdsEnabled:
          (json['auto_ads_enabled'] ?? json['autoAdsEnabled']) == true,
      headScriptCode:
          toStr(json['head_script_code'] ?? json['headScriptCode']) ?? '',
      slots: slots,
    );
  }

  Map<String, dynamic> toJson() => {
        'ads_enabled': adsEnabled,
        'global_ads_enabled': globalAdsEnabled,
        'user_ads_enabled': userAdsEnabled,
        'admin_ads_disabled': adminAdsDisabled,
        'publisher_id': publisherId,
        'auto_ads_enabled': autoAdsEnabled,
        'head_script_code': headScriptCode,
        'slots': slots.map((s) => s.toJson()).toList(),
      };
}

class UserAdPreference {
  const UserAdPreference({
    required this.userId,
    required this.userAdsEnabled,
    required this.adminAdsDisabled,
    required this.globalAdsEnabled,
    required this.effectiveAdsEnabled,
    this.note,
    this.updatedAt,
  });

  final String userId;
  final bool userAdsEnabled;
  final bool adminAdsDisabled;
  final bool globalAdsEnabled;
  final bool effectiveAdsEnabled;
  final String? note;
  final String? updatedAt;

  factory UserAdPreference.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    final rawNote = toStr(json['note'])?.trim();
    return UserAdPreference(
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      userAdsEnabled:
          (json['user_ads_enabled'] ?? json['userAdsEnabled'] ?? true) == true,
      adminAdsDisabled:
          (json['admin_ads_disabled'] ?? json['adminAdsDisabled']) == true,
      globalAdsEnabled:
          (json['global_ads_enabled'] ?? json['globalAdsEnabled'] ?? true) ==
              true,
      effectiveAdsEnabled:
          (json['effective_ads_enabled'] ?? json['effectiveAdsEnabled']) ==
              true,
      note: rawNote != null && rawNote.isNotEmpty ? rawNote : null,
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }
}

double? _toFiniteDouble(Object? val) {
  if (val is num && val.isFinite) return val.toDouble();
  if (val is String) {
    final parsed = double.tryParse(val.trim());
    if (parsed != null && parsed.isFinite) return parsed;
  }
  return null;
}

List<String> _toStringList(Object? val) {
  if (val is! List) return const [];
  final seen = <String>{};
  final out = <String>[];
  for (final item in val) {
    if (item is! String) continue;
    final cleaned = item.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) continue;
    final key = cleaned.toLowerCase();
    if (seen.contains(key)) continue;
    seen.add(key);
    out.add(cleaned);
  }
  return out;
}

Map<String, double> _toWeightMap(Object? val) {
  final out = <String, double>{};
  if (val is List) {
    for (final item in val) {
      if (item is String && item.trim().isNotEmpty) {
        out[item.trim()] = 1.0;
        continue;
      }
      final rec = asMap(item);
      if (rec == null) continue;
      final label = toStr(
        rec['keyword'] ??
            rec['name'] ??
            rec['label'] ??
            rec['source'] ??
            rec['category'] ??
            rec['key'],
      )?.trim();
      final score = _toFiniteDouble(
        rec['weight'] ??
            rec['score'] ??
            rec['affinity'] ??
            rec['value'] ??
            rec['count'],
      );
      if (label != null && label.isNotEmpty && score != null) {
        out[label] = score;
      }
    }
    return out;
  }

  final obj = asMap(val);
  if (obj == null) return out;
  obj.forEach((k, v) {
    final label = k.trim();
    if (label.isEmpty) return;
    final numVal = _toFiniteDouble(v);
    if (numVal != null) {
      out[label] = numVal;
    }
  });
  return out;
}

class MemorySettings {
  const MemorySettings({
    this.memoryEnabled = true,
    this.personalizationStrength = 0.5,
    this.retainDays = 90,
    this.allowCrossSession = true,
    this.explicitInterests = const [],
    this.blockedTopics = const [],
    this.updatedAt,
  });

  final bool memoryEnabled;
  final double personalizationStrength;
  final int retainDays;
  final bool allowCrossSession;
  final List<String> explicitInterests;
  final List<String> blockedTopics;
  final String? updatedAt;

  MemorySettings copyWith({
    bool? memoryEnabled,
    double? personalizationStrength,
    int? retainDays,
    bool? allowCrossSession,
    List<String>? explicitInterests,
    List<String>? blockedTopics,
    String? updatedAt,
  }) {
    return MemorySettings(
      memoryEnabled: memoryEnabled ?? this.memoryEnabled,
      personalizationStrength:
          personalizationStrength ?? this.personalizationStrength,
      retainDays: retainDays ?? this.retainDays,
      allowCrossSession: allowCrossSession ?? this.allowCrossSession,
      explicitInterests: explicitInterests ?? this.explicitInterests,
      blockedTopics: blockedTopics ?? this.blockedTopics,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory MemorySettings.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final rawStrength = _toFiniteDouble(
      json['personalization_strength'] ?? json['personalizationStrength'],
    );
    final clampedStrength = rawStrength != null
        ? (rawStrength.clamp(0.0, 1.0) * 100).round() / 100.0
        : 0.5;

    final rawRetain = toInt(json['retain_days'] ?? json['retainDays']);
    final retainDays = rawRetain != null ? rawRetain.clamp(1, 365) : 90;

    final rawEnabled = json['memory_enabled'] ?? json['memoryEnabled'];
    final rawCross =
        json['allow_cross_session'] ?? json['allowCrossSession'];

    return MemorySettings(
      memoryEnabled: rawEnabled is bool ? rawEnabled : true,
      personalizationStrength: clampedStrength,
      retainDays: retainDays,
      allowCrossSession: rawCross is bool ? rawCross : true,
      explicitInterests: _toStringList(
        json['explicit_interests'] ?? json['explicitInterests'],
      ),
      blockedTopics: _toStringList(
        json['blocked_topics'] ?? json['blockedTopics'],
      ),
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }
}

class MemoryProfile {
  const MemoryProfile({
    this.hasProfile = false,
    this.interestKeywords = const {},
    this.sourceAffinity = const {},
    this.categoryWeights = const {},
    this.timePreference = const {},
    this.version = 0,
    this.updatedAt,
  });

  final bool hasProfile;
  final Map<String, double> interestKeywords;
  final Map<String, double> sourceAffinity;
  final Map<String, double> categoryWeights;
  final Map<String, double> timePreference;
  final int version;
  final String? updatedAt;

  factory MemoryProfile.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final interestKeywords = _toWeightMap(
      json['interest_keywords'] ?? json['interestKeywords'],
    );
    final sourceAffinity = _toWeightMap(
      json['source_affinity'] ?? json['sourceAffinity'],
    );
    final categoryWeights = _toWeightMap(
      json['category_weights'] ?? json['categoryWeights'],
    );
    final timePreference = _toWeightMap(
      json['time_preference'] ?? json['timePreference'],
    );

    final hasAnySignal = interestKeywords.isNotEmpty ||
        sourceAffinity.isNotEmpty ||
        categoryWeights.isNotEmpty ||
        timePreference.isNotEmpty;

    final rawHas = json['has_profile'] ?? json['hasProfile'];

    return MemoryProfile(
      hasProfile: rawHas is bool ? rawHas : hasAnySignal,
      interestKeywords: interestKeywords,
      sourceAffinity: sourceAffinity,
      categoryWeights: categoryWeights,
      timePreference: timePreference,
      version: toInt(
            json['version'] ??
                json['profile_version'] ??
                json['profileVersion'],
          ) ??
          0,
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }
}

class MemoryStats {
  const MemoryStats({
    this.clicksLast30Days = 0,
    this.searchesLast30Days = 0,
    this.hasLongTermProfile = false,
    this.learnedKeywordsCount = 0,
    this.profileVersion = 0,
  });

  final int clicksLast30Days;
  final int searchesLast30Days;
  final bool hasLongTermProfile;
  final int learnedKeywordsCount;
  final int profileVersion;

  MemoryStats copyWith({
    int? clicksLast30Days,
    int? searchesLast30Days,
    bool? hasLongTermProfile,
    int? learnedKeywordsCount,
    int? profileVersion,
  }) {
    return MemoryStats(
      clicksLast30Days: clicksLast30Days ?? this.clicksLast30Days,
      searchesLast30Days: searchesLast30Days ?? this.searchesLast30Days,
      hasLongTermProfile: hasLongTermProfile ?? this.hasLongTermProfile,
      learnedKeywordsCount: learnedKeywordsCount ?? this.learnedKeywordsCount,
      profileVersion: profileVersion ?? this.profileVersion,
    );
  }

  factory MemoryStats.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    int nonNegInt(Object? val) {
      final parsed = toInt(val) ?? 0;
      return parsed < 0 ? 0 : parsed;
    }

    return MemoryStats(
      clicksLast30Days: nonNegInt(
        json['clicks_last_30_days'] ??
            json['clicksLast30Days'] ??
            json['clicks'],
      ),
      searchesLast30Days: nonNegInt(
        json['searches_last_30_days'] ??
            json['searchesLast30Days'] ??
            json['searches'],
      ),
      hasLongTermProfile: (json['has_long_term_profile'] ??
              json['hasLongTermProfile'] ??
              json['has_profile']) ==
          true,
      learnedKeywordsCount: nonNegInt(
        json['learned_keywords_count'] ??
            json['learnedKeywordsCount'] ??
            json['keywords_count'],
      ),
      profileVersion: nonNegInt(
        json['profile_version'] ?? json['profileVersion'] ?? json['version'],
      ),
    );
  }
}

enum TimeOfDaySlot { morning, afternoon, evening, night }

extension TimeOfDaySlotX on TimeOfDaySlot {
  String get key {
    switch (this) {
      case TimeOfDaySlot.morning:
        return 'morning';
      case TimeOfDaySlot.afternoon:
        return 'afternoon';
      case TimeOfDaySlot.evening:
        return 'evening';
      case TimeOfDaySlot.night:
        return 'night';
    }
  }

  static TimeOfDaySlot? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'morning':
        return TimeOfDaySlot.morning;
      case 'afternoon':
        return TimeOfDaySlot.afternoon;
      case 'evening':
        return TimeOfDaySlot.evening;
      case 'night':
        return TimeOfDaySlot.night;
      default:
        return null;
    }
  }
}

Map<TimeOfDaySlot, UserPromptItem?> createEmptyPromptSlots() => {
      for (final slot in TimeOfDaySlot.values) slot: null,
    };

class UserPromptItem {
  const UserPromptItem({
    required this.id,
    required this.userId,
    required this.timeOfDay,
    required this.prompt,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final TimeOfDaySlot timeOfDay;
  final String prompt;
  final bool isActive;
  final String? createdAt;
  final String? updatedAt;

  static UserPromptItem? tryFromJson(Object? raw) {
    final top = asMap(raw);
    if (top == null) return null;
    final nested = asMap(top['data']);
    final json =
        nested != null &&
                (nested.containsKey('time_of_day') ||
                    nested.containsKey('timeOfDay'))
            ? nested
            : top;

    final slot =
        TimeOfDaySlotX.tryParse(json['time_of_day'] ?? json['timeOfDay']);
    if (slot == null) return null;

    final rawActive = json['is_active'] ?? json['isActive'];
    return UserPromptItem(
      id: toInt(json['id']) ?? 0,
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      timeOfDay: slot,
      prompt: toStr(json['prompt']) ?? '',
      isActive: rawActive is bool ? rawActive : true,
      createdAt: toStr(json['created_at'] ?? json['createdAt']),
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }
}

class UserPromptListData {
  const UserPromptListData({
    required this.items,
    required this.slots,
  });

  final List<UserPromptItem> items;
  final Map<TimeOfDaySlot, UserPromptItem?> slots;

  factory UserPromptListData.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final slots = createEmptyPromptSlots();
    final items = <UserPromptItem>[];

    final rawItems = json['items'] is List ? json['items'] as List : const [];
    for (final entry in rawItems) {
      final parsed = UserPromptItem.tryFromJson(entry);
      if (parsed != null) {
        items.add(parsed);
        slots[parsed.timeOfDay] = parsed;
      }
    }

    final rawSlots = asMap(json['slots']);
    if (rawSlots != null) {
      for (final slot in TimeOfDaySlot.values) {
        final parsed = UserPromptItem.tryFromJson(rawSlots[slot.key]);
        if (parsed != null) {
          slots[slot] = parsed;
          if (!items.any((item) => item.timeOfDay == slot)) {
            items.add(parsed);
          }
        }
      }
    }

    return UserPromptListData(items: items, slots: slots);
  }
}

class CurrentUserPromptData {
  const CurrentUserPromptData({
    required this.timeOfDay,
    required this.timezone,
    this.prompt,
  });

  final TimeOfDaySlot timeOfDay;
  final String timezone;
  final UserPromptItem? prompt;

  factory CurrentUserPromptData.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final slot =
        TimeOfDaySlotX.tryParse(json['time_of_day'] ?? json['timeOfDay']) ??
            TimeOfDaySlot.morning;
    final tz = toStr(json['timezone'])?.trim();
    return CurrentUserPromptData(
      timeOfDay: slot,
      timezone: (tz != null && tz.isNotEmpty) ? tz : 'Asia/Phnom_Penh',
      prompt: UserPromptItem.tryFromJson(json['prompt']),
    );
  }
}

class UserPromptSlotUpsertPayload {
  const UserPromptSlotUpsertPayload({
    required this.timeOfDay,
    required this.prompt,
    this.isActive = true,
  });

  final TimeOfDaySlot timeOfDay;
  final String prompt;
  final bool isActive;
}

class BotMembershipItem {
  const BotMembershipItem({
    required this.telegramUserId,
    this.userId,
    this.username,
    this.firstName,
    this.lastName,
    this.chatId,
    this.startParam,
    required this.status,
    this.joinedAt,
    this.leftAt,
    this.updatedAt,
  });

  final int telegramUserId;
  final String? userId;
  final String? username;
  final String? firstName;
  final String? lastName;
  final int? chatId;
  final String? startParam;
  final String status; // 'joined' or 'left'
  final String? joinedAt;
  final String? leftAt;
  final String? updatedAt;

  static BotMembershipItem? tryFromJson(Object? raw) {
    final json = asMap(raw);
    if (json == null) return null;
    final telegramUserId =
        toInt(json['telegram_user_id'] ?? json['telegramUserId']);
    if (telegramUserId == null) return null;

    final rawStatus = toStr(json['status'])?.trim().toLowerCase();
    return BotMembershipItem(
      telegramUserId: telegramUserId,
      userId: toStr(json['user_id'] ?? json['userId']),
      username: toStr(json['username']),
      firstName: toStr(json['first_name'] ?? json['firstName']),
      lastName: toStr(json['last_name'] ?? json['lastName']),
      chatId: toInt(json['chat_id'] ?? json['chatId']),
      startParam: toStr(json['start_param'] ?? json['startParam']),
      status: rawStatus == 'left' ? 'left' : 'joined',
      joinedAt: toStr(json['joined_at'] ?? json['joinedAt']),
      leftAt: toStr(json['left_at'] ?? json['leftAt']),
      updatedAt: toStr(json['updated_at'] ?? json['updatedAt']),
    );
  }
}

class BotStatusData {
  const BotStatusData({
    required this.userId,
    required this.joined,
    required this.memberships,
  });

  final String userId;
  final bool joined;
  final List<BotMembershipItem> memberships;

  factory BotStatusData.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final rawMemberships =
        json['memberships'] is List ? json['memberships'] as List : const [];
    final memberships = <BotMembershipItem>[];
    for (final item in rawMemberships) {
      final parsed = BotMembershipItem.tryFromJson(item);
      if (parsed != null) memberships.add(parsed);
    }

    return BotStatusData(
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      joined: json['joined'] == true,
      memberships: memberships,
    );
  }
}

class BotJoinData {
  const BotJoinData({required this.redirectUrl});

  final String redirectUrl;

  factory BotJoinData.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;
    return BotJoinData(
      redirectUrl:
          toStr(json['redirect_url'] ?? json['redirectUrl'] ?? json['url']) ??
              '',
    );
  }
}

class BotLeaveData {
  const BotLeaveData({
    required this.userId,
    required this.removedCount,
    required this.deletedMessagesCount,
    required this.removed,
  });

  final String userId;
  final int removedCount;
  final int deletedMessagesCount;
  final List<BotMembershipItem> removed;

  factory BotLeaveData.fromJson(Object? raw) {
    final top = asMap(raw) ?? const <String, dynamic>{};
    final nested = asMap(top['data']);
    final json = nested ?? top;

    final rawRemoved =
        json['removed'] is List ? json['removed'] as List : const [];
    final removed = <BotMembershipItem>[];
    for (final item in rawRemoved) {
      final parsed = BotMembershipItem.tryFromJson(item);
      if (parsed != null) removed.add(parsed);
    }

    return BotLeaveData(
      userId: toStr(json['user_id'] ?? json['userId']) ?? '',
      removedCount: toInt(json['removed_count'] ?? json['removedCount']) ??
          removed.length,
      deletedMessagesCount: toInt(
            json['deleted_messages_count'] ?? json['deletedMessagesCount'],
          ) ??
          0,
      removed: removed,
    );
  }
}

// --- Markets (Gold, Crypto, Exchange Rates) ---

enum MarketKind { gold, crypto, fx }

extension MarketKindX on MarketKind {
  String get key {
    switch (this) {
      case MarketKind.gold:
        return 'gold';
      case MarketKind.crypto:
        return 'crypto';
      case MarketKind.fx:
        return 'fx';
    }
  }
}

enum GoldMarketScope { all, world, cambodia }

extension GoldMarketScopeX on GoldMarketScope {
  String get key {
    switch (this) {
      case GoldMarketScope.all:
        return 'all';
      case GoldMarketScope.world:
        return 'world';
      case GoldMarketScope.cambodia:
        return 'cambodia';
    }
  }
}

enum MarketNewsLang { all, en, km }

extension MarketNewsLangX on MarketNewsLang {
  String get key {
    switch (this) {
      case MarketNewsLang.all:
        return 'all';
      case MarketNewsLang.en:
        return 'en';
      case MarketNewsLang.km:
        return 'km';
    }
  }
}

double? toNullableDecimal(Object? val) {
  if (val == null) return null;
  if (val is num) return val.isFinite ? val.toDouble() : null;
  if (val is String) {
    final cleaned = val.trim().replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    return (parsed != null && parsed.isFinite) ? parsed : null;
  }
  return null;
}

List<dynamic> extractMarketArray(Object? raw) {
  if (raw is List) return raw;
  final map = asMap(raw);
  if (map == null) return const [];
  final data = map['data'];
  if (data is List) return data;
  final nested = asMap(data);
  if (nested != null) {
    for (final k in const ['items', 'results', 'rows', 'data']) {
      final candidate = nested[k];
      if (candidate is List) return candidate;
    }
  }
  for (final k in const ['items', 'results', 'rows']) {
    final candidate = map[k];
    if (candidate is List) return candidate;
  }
  return const [];
}

class GoldPriceItem {
  const GoldPriceItem({
    required this.id,
    required this.sourceName,
    required this.market,
    this.itemName,
    this.purity,
    required this.currency,
    required this.unit,
    this.buyPrice,
    this.sellPrice,
    this.spotPrice,
    this.priceUsdPerGram,
    this.quotedAt,
    required this.scrapedAt,
  });

  final int id;
  final String sourceName;
  final String market;
  final String? itemName;
  final String? purity;
  final String currency;
  final String unit;
  final double? buyPrice;
  final double? sellPrice;
  final double? spotPrice;
  final double? priceUsdPerGram;
  final String? quotedAt;
  final String scrapedAt;

  double? get primaryPrice =>
      spotPrice ?? sellPrice ?? buyPrice ?? priceUsdPerGram;

  String get identityKey =>
      '$market|${sourceName.toLowerCase()}|${(purity ?? '').toLowerCase()}|${unit.toLowerCase()}';
}

class CryptoPriceItem {
  const CryptoPriceItem({
    required this.id,
    required this.sourceName,
    required this.symbol,
    this.name,
    this.priceUsd,
    this.priceKhr,
    this.change24hPct,
    this.marketCapUsd,
    this.volume24hUsd,
    this.quotedAt,
    required this.scrapedAt,
  });

  final int id;
  final String sourceName;
  final String symbol;
  final String? name;
  final double? priceUsd;
  final double? priceKhr;
  final double? change24hPct;
  final double? marketCapUsd;
  final double? volume24hUsd;
  final String? quotedAt;
  final String scrapedAt;
}

class ExchangeRateItem {
  const ExchangeRateItem({
    required this.id,
    required this.sourceName,
    required this.baseCurrency,
    required this.targetCurrency,
    this.buyRate,
    this.sellRate,
    this.midRate,
    this.quotedAt,
    required this.scrapedAt,
  });

  final int id;
  final String sourceName;
  final String baseCurrency;
  final String targetCurrency;
  final double? buyRate;
  final double? sellRate;
  final double? midRate;
  final String? quotedAt;
  final String scrapedAt;

  String get pairLabel => '$baseCurrency/$targetCurrency';

  double? get primaryRate => midRate ?? sellRate ?? buyRate;
}

class MarketNewsArticle {
  const MarketNewsArticle({
    required this.marketKind,
    this.id,
    this.source,
    this.url,
    required this.title,
    this.slug,
    this.summary,
    this.imageUrl = '',
    this.logoUrl,
    this.category,
    this.language,
    this.publishedAt,
    this.scrapedAt,
  });

  final MarketKind marketKind;
  final int? id;
  final String? source;
  final String? url;
  final String title;
  final String? slug;
  final String? summary;
  final String imageUrl;
  final String? logoUrl;
  final String? category;
  final String? language;
  final String? publishedAt;
  final String? scrapedAt;
}

List<GoldPriceItem> parseGoldPriceList(Object? raw) {
  final out = <GoldPriceItem>[];
  for (final entry in extractMarketArray(raw)) {
    final json = asMap(entry);
    if (json == null) continue;
    final id = toInt(json['id']) ?? out.length + 1;
    out.add(
      GoldPriceItem(
        id: id,
        sourceName: toStr(json['source_name'] ?? json['sourceName']) ?? '',
        market: (toStr(json['market']) ?? 'world').toLowerCase(),
        itemName: toStr(json['item_name'] ?? json['itemName']),
        purity: toStr(json['purity']),
        currency: (toStr(json['currency']) ?? 'USD').toUpperCase(),
        unit: toStr(json['unit']) ?? '',
        buyPrice: toNullableDecimal(json['buy_price'] ?? json['buyPrice']),
        sellPrice: toNullableDecimal(json['sell_price'] ?? json['sellPrice']),
        spotPrice: toNullableDecimal(json['spot_price'] ?? json['spotPrice']),
        priceUsdPerGram: toNullableDecimal(
          json['price_usd_per_gram'] ?? json['priceUsdPerGram'],
        ),
        quotedAt: toStr(json['quoted_at'] ?? json['quotedAt']),
        scrapedAt: toStr(json['scraped_at'] ?? json['scrapedAt']) ?? '',
      ),
    );
  }
  return out;
}

List<CryptoPriceItem> parseCryptoPriceList(Object? raw) {
  final out = <CryptoPriceItem>[];
  for (final entry in extractMarketArray(raw)) {
    final json = asMap(entry);
    if (json == null) continue;
    final symbol = (toStr(json['symbol']) ?? '').trim().toUpperCase();
    if (symbol.isEmpty) continue;
    out.add(
      CryptoPriceItem(
        id: toInt(json['id']) ?? out.length + 1,
        sourceName: toStr(json['source_name'] ?? json['sourceName']) ?? '',
        symbol: symbol,
        name: toStr(json['name']),
        priceUsd: toNullableDecimal(json['price_usd'] ?? json['priceUsd']),
        priceKhr: toNullableDecimal(json['price_khr'] ?? json['priceKhr']),
        change24hPct:
            toNullableDecimal(json['change_24h_pct'] ?? json['change24hPct']),
        marketCapUsd:
            toNullableDecimal(json['market_cap_usd'] ?? json['marketCapUsd']),
        volume24hUsd:
            toNullableDecimal(json['volume_24h_usd'] ?? json['volume24hUsd']),
        quotedAt: toStr(json['quoted_at'] ?? json['quotedAt']),
        scrapedAt: toStr(json['scraped_at'] ?? json['scrapedAt']) ?? '',
      ),
    );
  }
  return out;
}

List<ExchangeRateItem> parseExchangeRateList(Object? raw) {
  final out = <ExchangeRateItem>[];
  for (final entry in extractMarketArray(raw)) {
    final json = asMap(entry);
    if (json == null) continue;
    final base =
        (toStr(json['base_currency'] ?? json['baseCurrency']) ?? '')
            .trim()
            .toUpperCase();
    final target =
        (toStr(json['target_currency'] ?? json['targetCurrency']) ?? '')
            .trim()
            .toUpperCase();
    if (base.isEmpty || target.isEmpty) continue;
    out.add(
      ExchangeRateItem(
        id: toInt(json['id']) ?? out.length + 1,
        sourceName: toStr(json['source_name'] ?? json['sourceName']) ?? '',
        baseCurrency: base,
        targetCurrency: target,
        buyRate: toNullableDecimal(json['buy_rate'] ?? json['buyRate']),
        sellRate: toNullableDecimal(json['sell_rate'] ?? json['sellRate']),
        midRate: toNullableDecimal(json['mid_rate'] ?? json['midRate']),
        quotedAt: toStr(json['quoted_at'] ?? json['quotedAt']),
        scrapedAt: toStr(json['scraped_at'] ?? json['scrapedAt']) ?? '',
      ),
    );
  }
  return out;
}

List<MarketNewsArticle> parseMarketNewsList(
  Object? raw,
  MarketKind marketKind,
) {
  final out = <MarketNewsArticle>[];
  for (final entry in extractMarketArray(raw)) {
    final json = asMap(entry);
    if (json == null) continue;
    final title = toStr(json['title']) ?? '';
    final url = toSafeHttpUrl(toStr(json['url']));
    if (title.isEmpty && url == null) continue;
    out.add(
      MarketNewsArticle(
        marketKind: marketKind,
        id: toInt(json['id']),
        source: toStr(json['source']),
        url: url,
        title: title,
        slug: toStr(json['slug']),
        summary: toStr(json['summary']),
        imageUrl: toSafeHttpUrl(toStr(json['image_url'] ?? json['imageUrl'])) ??
            '',
        logoUrl: toSafeHttpUrl(toStr(json['logo_url'] ?? json['logoUrl'])),
        category: toStr(json['category']),
        language: toStr(json['language']),
        publishedAt: toStr(json['published_at'] ?? json['publishedAt']),
        scrapedAt: toStr(json['scraped_at'] ?? json['scrapedAt']),
      ),
    );
  }
  return out;
}

