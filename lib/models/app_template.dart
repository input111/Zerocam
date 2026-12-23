enum FieldKey {
  time,
  project,
  address,
  coords,
  altitude,
  accuracy,
  weather,
  remark,
}

const List<FieldKey> kFieldOrder = [
  FieldKey.time,
  FieldKey.project,
  FieldKey.address,
  FieldKey.coords,
  FieldKey.altitude,
  FieldKey.accuracy,
  FieldKey.weather,
  FieldKey.remark,
];

const Map<FieldKey, String> kFieldLabels = {
  FieldKey.time: '时间',
  FieldKey.project: '项目名称',
  FieldKey.address: '详细地址',
  FieldKey.coords: '经纬度',
  FieldKey.altitude: '海拔',
  FieldKey.accuracy: '定位精度',
  FieldKey.weather: '天气',
  FieldKey.remark: '备注',
};

const String kDefaultActiveTemplateId = 'official';

class TemplateDefinition {
  const TemplateDefinition({
    required this.id,
    required this.name,
    required this.photoAsset,
    required this.alt,
    required this.project,
    required this.remark,
    required this.weather,
    required this.defaultFields,
    required this.metaLabel,
    required this.categories,
    required this.search,
  });

  final String id;
  final String name;
  final String photoAsset;
  final String alt;
  final String project;
  final String remark;
  final String weather;
  final Map<FieldKey, bool> defaultFields;
  final String metaLabel;
  final List<String> categories;
  final String search;

  bool get isYuanDao => id == 'yuandao';
  bool get isOfficial => id == 'official';
}

/// 可编辑的模板静态文字。时间、位置、精度等仍来自真实拍摄数据。
class TemplateContent {
  const TemplateContent({
    required this.project,
    required this.remark,
    required this.weather,
  });

  final String project;
  final String remark;
  final String weather;

  factory TemplateContent.fromDefinition(TemplateDefinition definition) {
    return TemplateContent(
      project: definition.project,
      remark: definition.remark,
      weather: definition.weather,
    );
  }

  factory TemplateContent.fromJson(Map<String, dynamic> json) {
    String read(String key) => json[key] is String ? json[key] as String : '';
    return TemplateContent(
      project: read('project'),
      remark: read('remark'),
      weather: read('weather'),
    );
  }

  Map<String, dynamic> toJson() => {
    'project': project,
    'remark': remark,
    'weather': weather,
  };
}

class ActiveTemplate {
  const ActiveTemplate({
    required this.templateId,
    required this.name,
    required this.fields,
  });

  final String templateId;
  final String name;
  final Map<FieldKey, bool> fields;

  TemplateDefinition get definition => templateById(templateId);

  ActiveTemplate copyWith({String? name, Map<FieldKey, bool>? fields}) {
    return ActiveTemplate(
      templateId: templateId,
      name: name ?? this.name,
      fields: fields ?? this.fields,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': templateId,
    'name': name,
    'fields': {
      for (final key in FieldKey.values) key.name: fields[key] ?? false,
    },
  };

  static ActiveTemplate fromJson(
    Map<String, dynamic> json, {
    ActiveTemplate? fallback,
  }) {
    final id = json['id'];
    if (id is! String || templateByIdOrNull(id) == null) {
      return fallback ?? defaultActiveTemplate();
    }
    final definition = templateById(id);
    final rawName = json['name'];
    final rawFields = json['fields'];
    final fields = <FieldKey, bool>{};
    for (final key in FieldKey.values) {
      final rawValue = rawFields is Map
          ? rawFields[key.name]
          : definition.defaultFields[key];
      fields[key] = rawValue is bool
          ? rawValue
          : (definition.defaultFields[key] ?? false);
    }
    return ActiveTemplate(
      templateId: id,
      name: rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : definition.name,
      fields: fields,
    );
  }
}

ActiveTemplate defaultActiveTemplate() {
  final definition = templateById(kDefaultActiveTemplateId);
  return ActiveTemplate(
    templateId: definition.id,
    name: definition.name,
    fields: Map<FieldKey, bool>.from(definition.defaultFields),
  );
}

Map<FieldKey, bool> fieldsOf(String templateId) {
  return Map<FieldKey, bool>.from(templateById(templateId).defaultFields);
}

TemplateDefinition? templateByIdOrNull(String id) {
  for (final template in kTemplates) {
    if (template.id == id) return template;
  }
  return null;
}

TemplateDefinition templateById(String id) {
  return templateByIdOrNull(id) ??
      templateByIdOrNull('engineering') ??
      kTemplates.first;
}

String fieldLabel(FieldKey key, {bool isYuanDao = false}) {
  if (isYuanDao && key == FieldKey.project) return '现场标签';
  return kFieldLabels[key] ?? key.name;
}

int fieldCount(Map<FieldKey, bool> fields) {
  return kFieldOrder.where((key) => fields[key] == true).length;
}

String photoAssetFor(String templateId) => templateById(templateId).photoAsset;

const List<TemplateDefinition> kTemplates = [
  TemplateDefinition(
    id: 'official',
    name: '零点相机',
    photoAsset: 'assets/images/office-1497366754035.jpg',
    alt: '明亮的现代办公室与玻璃隔断',
    project: '现场记录',
    remark: '真实时间 · 真实地点',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '官方',
    categories: ['官方'],
    search: '零点相机 官方 标准 默认 品牌 现场记录 时间 地址 经纬度 精度 备注',
  ),
  TemplateDefinition(
    id: 'yuandao',
    name: '⚪道经纬度',
    photoAsset: 'assets/images/desk-speakers.jpg',
    alt: '录音室木桌上的监听音箱、耳机与屏幕',
    project: '现场拍照',
    remark: '现场记录',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: false,
    },
    metaLabel: '经纬度',
    categories: ['工程', '考勤'],
    search: '⚪道经纬度 经纬度 经度 纬度 地址 时间 现场拍照',
  ),
  TemplateDefinition(
    id: 'engineering',
    name: '工程巡检',
    photoAsset: 'assets/images/construction-1216589.jpg',
    alt: '两名戴安全帽的工程师在施工现场核对图纸',
    project: '工程巡检',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: true,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: false,
    },
    metaLabel: '工程',
    categories: ['工程', '巡检'],
    search: '工程巡检 工程 巡检 项目 时间 地址 经纬度 海拔 精度',
  ),
  TemplateDefinition(
    id: 'attendance',
    name: '到岗打卡',
    photoAsset: 'assets/images/office-1497366754035.jpg',
    alt: '办公室走廊与通透的玻璃隔断',
    project: '到岗打卡',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: false,
    },
    metaLabel: '考勤',
    categories: ['考勤'],
    search: '到岗打卡 考勤 项目 时间 地址 定位精度',
  ),
  TemplateDefinition(
    id: 'evidence',
    name: '现场取证',
    photoAsset: 'assets/images/street-1449824913935.jpg',
    alt: '高楼之间的城市街道与车流',
    project: '',
    remark: '现场取证',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: false,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '取证',
    categories: ['工程'],
    search: '现场取证 工程 取证 时间 地址 经纬度 精度 备注',
  ),
  TemplateDefinition(
    id: 'patrol',
    name: '安全巡查',
    photoAsset: 'assets/images/warehouse-4483610.jpg',
    alt: '仓储货架之间整齐的通道',
    project: '安全巡查',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '巡检',
    categories: ['巡检', '工程'],
    search: '安全巡查 巡检 工程 项目 时间 地址 备注',
  ),
  TemplateDefinition(
    id: 'visit',
    name: '外勤拜访',
    photoAsset: 'assets/images/desk-380769.jpg',
    alt: '窗边明亮的办公桌与电脑',
    project: '外勤拜访',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '外勤',
    categories: ['考勤'],
    search: '外勤拜访 考勤 客户 项目 时间 地址 备注',
  ),
  TemplateDefinition(
    id: 'store',
    name: '门店陈列',
    photoAsset: 'assets/images/store-1441986300917.jpg',
    alt: '买手店内的衣架与陈列台',
    project: '门店陈列',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '门店',
    categories: ['考勤'],
    search: '门店陈列 门店 考勤 陈列 项目 时间 地址 备注',
  ),
  TemplateDefinition(
    id: 'acceptance',
    name: '交付验收',
    photoAsset: 'assets/images/ai-photo-hotel-03.jpg',
    alt: '落地窗外的城市景观与现代室内',
    project: '交付验收',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '验收',
    categories: ['验收', '工程'],
    search: '交付验收 验收 工程 项目 时间 地址 经纬度 精度 备注',
  ),
  TemplateDefinition(
    id: 'daily',
    name: '零点日常',
    photoAsset: 'assets/images/ai-photo-drink-06.jpg',
    alt: '阳光窗台上的冰美式咖啡',
    project: '',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: false,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: true,
      FieldKey.remark: false,
    },
    metaLabel: '日常',
    categories: ['生活'],
    search: '零点日常 生活 时间 地址 天气',
  ),
  TemplateDefinition(
    id: 'construction',
    name: '施工记录',
    photoAsset: 'assets/images/construction-1216589.jpg',
    alt: '施工现场核对图纸',
    project: '施工记录',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: true,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '施工',
    categories: ['工程'],
    search: '施工记录 工程 施工 项目 时间 地址 经纬度 海拔 精度 备注',
  ),
  TemplateDefinition(
    id: 'warehouse',
    name: '仓储盘点',
    photoAsset: 'assets/images/warehouse-4483610.jpg',
    alt: '仓储货架与通道',
    project: '仓储盘点',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '仓储',
    categories: ['巡检'],
    search: '仓储盘点 巡检 仓储 库存 项目 时间 地址 备注',
  ),
  TemplateDefinition(
    id: 'meeting',
    name: '会议记录',
    photoAsset: 'assets/images/desk-380769.jpg',
    alt: '窗边的办公桌与电脑',
    project: '会议记录',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '会议',
    categories: ['考勤'],
    search: '会议记录 考勤 会议 项目 时间 地址 备注',
  ),
  TemplateDefinition(
    id: 'location',
    name: '位置打卡',
    photoAsset: 'assets/images/street-1449824913935.jpg',
    alt: '城市街道与建筑',
    project: '',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: false,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: false,
    },
    metaLabel: '定位',
    categories: ['考勤'],
    search: '位置打卡 考勤 定位 时间 地址 经纬度 精度',
  ),
  TemplateDefinition(
    id: 'quality',
    name: '质量巡检',
    photoAsset: 'assets/images/store-1441986300917.jpg',
    alt: '门店内的陈列与检查',
    project: '质量巡检',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: true,
      FieldKey.address: true,
      FieldKey.coords: true,
      FieldKey.altitude: false,
      FieldKey.accuracy: true,
      FieldKey.weather: false,
      FieldKey.remark: true,
    },
    metaLabel: '质量',
    categories: ['巡检', '验收'],
    search: '质量巡检 巡检 验收 质量 项目 时间 地址 经纬度 精度 备注',
  ),
  TemplateDefinition(
    id: 'lifestyle',
    name: '生活随拍',
    photoAsset: 'assets/images/ai-photo-drink-06.jpg',
    alt: '阳光窗台上的饮品',
    project: '',
    remark: '',
    weather: '',
    defaultFields: {
      FieldKey.time: true,
      FieldKey.project: false,
      FieldKey.address: true,
      FieldKey.coords: false,
      FieldKey.altitude: false,
      FieldKey.accuracy: false,
      FieldKey.weather: true,
      FieldKey.remark: true,
    },
    metaLabel: '生活',
    categories: ['生活'],
    search: '生活随拍 生活 时间 地址 天气 备注',
  ),
];
