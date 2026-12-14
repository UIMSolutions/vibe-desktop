module application.tasks;
import domain.task;
import std.string : strip;
final class TaskService {
    private TaskRepository repository;
    private uint nextId=1;
    this(TaskRepository repository){if(repository is null)throw new Exception("Repository required");this.repository=repository;}
    Task[] list(){return repository.list();}
    void create(string title){title=title.strip;if(!title.length||title.length>200)throw new Exception("Invalid task title");repository.add(Task(nextId++,title));}
}
