module domain.task;
struct Task { uint id; string title; }
interface TaskRepository {
    Task[] list();
    void add(Task task);
}
