/*
 * Copyright 2026 dbench-harness Contributors
 */
package cn.dbench.harness.ui.api;

import java.io.IOException;
import java.nio.charset.StandardCharsets;

import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import cn.dbench.harness.ui.JsonUtil;
import cn.dbench.harness.ui.BenchmarkTargetResolver;

public class ClusterConfigServlet extends HttpServlet {
  private static final long serialVersionUID = 1L;

  @Override
  protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
    resp.setContentType("application/json;charset=UTF-8");
    resp.getOutputStream().write(
        JsonUtil.toJson(BenchmarkTargetResolver.resolveOverview()).getBytes(StandardCharsets.UTF_8));
  }
}
