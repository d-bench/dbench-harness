package cn.dbench.harness.ui.api;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;

import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import cn.dbench.harness.ui.ExperimentStateHolder;
import cn.dbench.harness.ui.JsonUtil;

public class ExperimentCurrentServlet extends HttpServlet {
  private static final long serialVersionUID = 1L;

  @Override
  protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
    resp.setContentType("application/json;charset=UTF-8");
    resp.setCharacterEncoding("UTF-8");
    Map<String, Object> snap = ExperimentStateHolder.snapshotForApi();
    resp.getOutputStream().write(JsonUtil.toJson(snap).getBytes(StandardCharsets.UTF_8));
  }
}
