package cn.dbench.harness.ui.api;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;

import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import cn.dbench.harness.ui.JsonUtil;
import cn.dbench.harness.control.ExperimentService;
import cn.dbench.harness.control.experiment.ExperimentConfig;
import cn.dbench.harness.control.experiment.ExperimentDocument;

public class ExperimentStartServlet extends HttpServlet {
  private static final long serialVersionUID = 1L;

  @Override
  protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
    resp.setContentType("application/json;charset=UTF-8");
    resp.setCharacterEncoding("UTF-8");

    try {
      String body = JsonUtil.readBody(req.getReader());
      ExperimentDocument doc = JsonUtil.fromJson(body, ExperimentDocument.class);
      if (doc == null || doc.getExperiment() == null) {
        writeError(resp, HttpServletResponse.SC_BAD_REQUEST, "request body must contain experiment");
        return;
      }
      ExperimentConfig config = normalize(doc.getExperiment());
      Map<String, Object> result = ExperimentService.getInstance().start(config);
      boolean started = Boolean.TRUE.equals(result.get("started"));
      int status = started ? HttpServletResponse.SC_ACCEPTED : HttpServletResponse.SC_CONFLICT;
      resp.setStatus(status);
      resp.getOutputStream().write(JsonUtil.toJson(result).getBytes(StandardCharsets.UTF_8));
    } catch (Exception e) {
      writeError(resp, HttpServletResponse.SC_BAD_REQUEST, e.getMessage());
    }
  }

  private static ExperimentConfig normalize(ExperimentConfig config) {
    if (config.getGovernor() == null) {
      config.setGovernor(new cn.dbench.harness.control.experiment.GovernorConfig());
    }
    if (config.getPhases() == null) {
      config.setPhases(new cn.dbench.harness.control.experiment.PhaseConfig());
    }
    if (config.getChaos() == null) {
      config.setChaos(new cn.dbench.harness.control.experiment.ChaosConfig());
    }
    if (config.getSnapshot() == null) {
      config.setSnapshot(new cn.dbench.harness.control.experiment.SnapshotConfig());
    }
    if (config.getVerify() == null) {
      config.setVerify(new cn.dbench.harness.control.experiment.VerifyConfig());
    }
    if (config.getReport() == null) {
      config.setReport(new cn.dbench.harness.control.experiment.ReportConfig());
    }
    if (config.getDriver().getSysbench() == null) {
      config.getDriver().setSysbench(
          new cn.dbench.harness.control.experiment.SysbenchConfig());
    }
    return config;
  }

  private static void writeError(HttpServletResponse resp, int status, String message) throws IOException {
    resp.setStatus(status);
    resp.getOutputStream().write(
        JsonUtil.toJson(java.util.Collections.singletonMap("error", message))
            .getBytes(StandardCharsets.UTF_8));
  }
}
