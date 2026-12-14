output "dashboards" {
  description = "Grafana dashboard URLs."
  value       = module.demo.dashboards
}

output "chart_values" {
  description = "The values the chart was installed with (no secrets)."
  value       = try(module.demo.chart_values, null)
}
