output "summary" {
  value = fileexists("${path.module}/summary.md") ? file("${path.module}/summary.md") : "The cleanup script wrote no summary."
}
