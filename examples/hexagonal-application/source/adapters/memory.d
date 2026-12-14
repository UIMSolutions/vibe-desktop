module adapters.memory;
import domain.task;
final class MemoryTaskRepository : TaskRepository {
    private Task[] tasks;
    Task[] list(){return tasks.dup;}
    void add(Task task){tasks~=task;}
}
