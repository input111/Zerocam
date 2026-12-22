import 'package:flutter/widgets.dart';

/// 用于相机页判断自己是否被其他路由覆盖，从而释放/恢复相机资源。
final RouteObserver<ModalRoute<dynamic>> appRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();
