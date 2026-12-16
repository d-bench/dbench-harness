package cn.dbench.harness.ui.api;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;

import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import cn.dbench.harness.ui.ExperimentStateHolder;
import cn.dbench.harness.ui.JsonUtil;
import cn.dbench.harness.ui.UIServerHolder;
import cn.dbench.harness.ui.UiServerConfig;
import cn.dbench.harness.ui.UiServerConfigHolder;
import cn.dbench.harness.control.ExperimentService;
import cn.dbench.harness.control.config.ExperimentPathResolver;
import cn.dbench.harness.util.BuildInfo;

public class ExperimentStatusServlet extends HttpServlet {
  private static final long serialVersionUID = 1L;

  @Override
  protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
    resp.setContentType("application/json;charset=UTF-8");
    resp.setCharacterEncoding("UTF-8");

    Map<String, Object> body = new LinkedHashMap<String, Object>();
    body.putAll(ExperimentService.getInstance().status());
    body.put("standalone_ui", UIServerHolder.isStandaloneActive());
    body.put("build", BuildInfo.snapshot());
    body.put("experiment_root", ExperimentPathResolver.resolveRoot().toString());
    body.put("realtime_metrics_hint",
        "Start UI first; runExperiment.sh runs a standalone JVM and ingests metrics into this UI.");
    body.put("ingest_endpoints", java.util.Arrays.asList(
        "/api/metrics/ingest", "/api/experiments/ingest"));

    UiServerConfig cfg = UiServerConfigHolder.get();
    if (cfg != null) {
      body.put("auth", cfg.publicAuthInfo());
    }

    Map<String, Object> current = ExperimentStateHolder.snapshotForApi();
    if (current != null && current.containsKey("experiment_id")) {
      body.put("current", current);
    }

    resp.getOutputStream().write(JsonUtil.toJson(body).getBytes(StandardCharsets.UTF_8));
  }
}
