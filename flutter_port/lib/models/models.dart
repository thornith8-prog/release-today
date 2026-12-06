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
  if (parsed.scheme != 'https' && parsed.scheme != 'http') return null;
  if (parsed.host.isEmpty) return null;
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
    final json = asMap(raw) ?? const <String, dynamic>{};
    return ArticleData(
      id: toInt(json['id']),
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
    final list = json['data'] is List ? json['data'] as List : const [];
    final rawPagination = asMap(json['pagination']);
    return ArticlesResponse(
      code: toInt(json['code']),
      status: toStr(json['status']),
      message: toStr(json['message']),
      topicId: toInt(json['topicId'] ?? json['topic_id']),
      data: list.map(ArticleData.fromJson).toList(),
      pagination: rawPagination != null
          ? ArticlesPagination.fromJson(rawPagination)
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
