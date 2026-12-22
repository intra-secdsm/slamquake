class_name PoolIdle
extends RefCounted
## Finds out, without ever blocking, whether the engine's worker threads have finished everything that was queued
## before the question. Shaders and pipelines are compiled there, and the engine has no signal for "all compiled".
##
## ask() puts one tiny job per worker thread at the end of the queue. The queue is first in, first out, so when all of
## these jobs are running at the same moment, each on a thread of its own, no thread can be busy with anything older.
## A job waits for the others GRACE at most: work that is queued later is never held up longer than that, and nothing
## can lock up, whatever the threads are doing. Call poll() once per frame until it answers.

enum { ASKED, BUSY, IDLE }

const GRACE := 3000          ## microseconds that a job waits for the others

var threads := pool_size()
var arrived := 0             ## how many threads were free at the last question
var _lock := Mutex.new()
var _deadline := 0
var _group := -1


## The number of worker threads (the engine has no call for it).
static func pool_size() -> int:
	var n: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	return OS.get_processor_count() if n < 0 else maxi(n, 1)


## Starts a question. Returns false if the last one hasn't been answered yet.
func ask() -> bool:
	if _group >= 0:
		return false
	arrived = 0
	_deadline = 0
	_group = WorkerThreadPool.add_group_task(_arrive, threads, threads, true, "PoolIdle")
	return true


## The answer to the last question: ASKED while it's still open, else BUSY or IDLE.
func poll() -> int:
	if _group < 0 or not WorkerThreadPool.is_group_task_completed(_group):
		return ASKED
	WorkerThreadPool.wait_for_group_task_completion(_group)      # frees it; it has ended, so this returns at once
	_group = -1
	return IDLE if arrived == threads else BUSY


## For whoever goes away while a question is open: the jobs must not outlive this object.
func finish() -> void:
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1


func _arrive(_i: int) -> void:
	_lock.lock()
	var now := Time.get_ticks_usec()
	if _deadline == 0:
		_deadline = now + GRACE
	var in_time := now < _deadline      # a thread may come back for a second job, but only after the deadline
	if in_time:
		arrived += 1
	_lock.unlock()
	while in_time and Time.get_ticks_usec() < _deadline:
		_lock.lock()
		var all := arrived == threads
		_lock.unlock()
		if all:
			return
		OS.delay_usec(100)
