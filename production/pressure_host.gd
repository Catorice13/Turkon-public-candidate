extends RefCounted
## Performance tests are opt-in on the designer's machine, never part of the VM smoke suite.
const MARKER := "res://../production/.tools/pressure-host.local"
const ADAPTER := "RTX 5080 Laptop GPU"


static func allowed(graphics: bool) -> bool:
	var machine := OS.get_environment("COMPUTERNAME")
	if machine.is_empty() or not FileAccess.file_exists(MARKER) or FileAccess.get_file_as_string(MARKER).strip_edges() != machine:
		printerr("HOST ONLY: no pressure tests on Claude's VM. Send the revision to the designer's PC.")
		return false
	if graphics and (DisplayServer.get_name() == "headless" or ADAPTER not in RenderingServer.get_video_adapter_name()):
		printerr("HOST ONLY: the designated RTX 5080 Laptop GPU is required.")
		return false
	return true
