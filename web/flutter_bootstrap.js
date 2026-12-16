{{flutter_js}}
{{flutter_build_config}}

(function () {
  var buildVersion = {{flutter_service_worker_version}};
  if (
    window._flutter &&
    _flutter.buildConfig &&
    Array.isArray(_flutter.buildConfig.builds)
  ) {
    for (var i = 0; i < _flutter.buildConfig.builds.length; i++) {
      var build = _flutter.buildConfig.builds[i];
      if (build && build.mainJsPath && build.mainJsPath.indexOf("?") === -1) {
        build.mainJsPath =
          build.mainJsPath + "?v=" + encodeURIComponent(buildVersion);
      }
    }
  }
})();

_flutter.loader.load();
