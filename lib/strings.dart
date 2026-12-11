/// Все строки интерфейса. Русский — основной язык приложения.
/// Вынесено отдельно, чтобы позже можно было добавить перевод.
class S {
  static const appName = 'Karoto';

  // Навигация
  static const menu = 'Меню';
  static const customRecipes = 'Пользовательские рецепты';
  static const fridge = 'Виртуальный холодильник';
  static const inventory = 'Кухонный инвентарь';
  static const recipeDb = 'База данных рецептов';
  static const search = 'Поиск';
  static const settings = 'Настройки';

  // Общее
  static const add = 'Добавить';
  static const delete = 'Удалить';
  static const save = 'Сохранить';
  static const cancel = 'Отмена';
  static const close = 'Закрыть';
  static const back = 'Назад';
  static const ok = 'Готово';
  static const name = 'Название';
  static const amount = 'Количество';
  static const amountShort = 'Кол-во';
  static const unit = 'Ед. изм.';
  static const ingredient = 'Ингредиент';
  static const ingredients = 'Ингредиенты';
  static const tools = 'Инвентарь';
  static const dishTypes = 'Тип блюда';
  static const steps = 'Шаги приготовления';
  static const cookTime = 'Время приготовления';
  static const expiry = 'Срок годности';
  static const empty = 'Пусто';
  static const required = 'Обязательное поле';

  // Холодильник
  static const fridgeEmpty =
      'Холодильник пуст. Добавьте продукты, чтобы приложение могло подбирать рецепты.';
  static const addProduct = 'Добавить продукт';
  static const expiresOn = 'Годен до';
  static const addedOn = 'Добавлено';
  static const noExpiry = 'Срок годности не указан';
  static const setExpiry = 'Указать срок годности...';
  static const changeExpiry = 'Изменить срок годности...';
  static const clearExpiry = 'Убрать срок';
  static const editProduct = 'Изменить продукт';
  static const duplicateProduct =
      'Такой продукт с этим сроком годности уже есть в холодильнике.';
  static const searchTool = 'Поиск инвентаря';
  static const nothingFound = 'Ничего не найдено';
  static const duplicateAllowed =
      'Один и тот же продукт можно добавить несколько раз с разными сроками годности.';
  static const expiringSoon = 'Скоро истекает срок';

  // Инвентарь
  static const inventoryEmpty =
      'Отметьте кухонный инвентарь, который у вас есть. Рецепты, требующие отсутствующих инструментов, не будут показываться в поиске.';

  // Пользовательские рецепты
  static const recipesEmpty =
      'Пока нет рецептов. Нажмите «+», чтобы создать первый.';
  static const newRecipe = 'Новый рецепт';
  static const editRecipe = 'Редактировать рецепт';
  static const recipeName = 'Название рецепта';
  static const addIngredientRow = 'Добавить ингредиент';
  static const pickTools = 'Выбрать инвентарь';
  static const pickTypes = 'Выбрать тип блюда';
  static const noSteps = 'Шаги не указаны';
  static const timeOptional = 'Необязательно, формат дд.чч.мм';
  static const days = 'д';
  static const hours = 'ч';
  static const minutes = 'м';

  // База рецептов
  static const dbEmpty = 'База рецептов пуста.';
  static const temporaryRecipe = 'временный';

  // Поиск
  static const minMatch = 'Минимальное совпадение';
  static const startSearch = 'Начать поиск';
  static const noResults = 'Подходящих рецептов не найдено.';
  static const results = 'Результаты';
  static const match = 'совпадение';
  static const usesExpiring = 'Использует продукт, который скоро истекает';
  static const missing = 'Не хватает';
  static const notEnough = 'мало';
  static const searchHint =
      'Поиск учитывает продукты в холодильнике и имеющийся инвентарь.';

  // Настройки
  static const customIngredients = 'Свои ингредиенты';
  static const customTools = 'Свой инвентарь';
  static const customTypes = 'Свои типы блюд';
  static const accentColor = 'Цвет акцента';
  static const background = 'Фон';
  static const backgroundWhite = 'Белый';
  static const backgroundDark = 'Тёмный';
  static const affordability = 'Дороговизна';
  static const newIngredient = 'Новый ингредиент';
  static const newTool = 'Новый инвентарь';
  static const newType = 'Новый тип блюда';
  static const notifications = 'Уведомления о сроках годности';
  static const notificationsHint =
      'Напоминание приходит, когда до конца срока остаётся 10% времени хранения или один день — что больше.';
  static const notificationsBlocked = 'Уведомления запрещены в системе';
  static const notificationsBlockedHint =
      'Разрешите уведомления для Karoto в настройках Android, иначе напоминания не появятся.';
  static const notificationsAllow = 'Разрешить';
  static const notificationsEnabled = 'Уведомления разрешены';
  static const about = 'О приложении';
  static const aboutText =
      'Karoto — офлайн-помощник для кухни. Все данные хранятся только на устройстве.';

  // Данные
  static const dataSection = 'Данные';
  static const exportData = 'Экспорт данных';
  static const importData = 'Импорт данных';
  static const deleteData = 'Удалить данные';
  static const exportUserContent = 'Экспортировать пользовательский контент';
  static const exportFull = 'Полный экспорт';
  static const importUserContent = 'Импорт пользовательского контента';
  static const importFull = 'Полный импорт';
  static const exportUserHint =
      'Свои рецепты, ингредиенты, инвентарь и типы блюд.';
  static const exportFullHint =
      'Всё из пользовательского контента плюс настройки, отметки инвентаря '
      'и содержимое холодильника.';
  static const importUserHint =
      'Добавит то, чего ещё нет. Существующие записи не изменит.';
  static const importFullHint =
      'Заменит все ваши данные содержимым файла.';
  static const importFullWarning =
      'Полный импорт удалит текущие пользовательские данные: свои рецепты, '
      'ингредиенты, инвентарь, типы блюд, настройки, отметки инвентаря и '
      'содержимое холодильника. Встроенные рецепты останутся.\n\n'
      'Продолжить?';
  static const deleteWarning =
      'Все ваши данные будут стёрты безвозвратно: свои рецепты, ингредиенты, '
      'инвентарь, типы блюд, настройки, отметки инвентаря и содержимое '
      'холодильника. Встроенные рецепты останутся.\n\n'
      'Если эти данные вам ещё нужны, сначала сделайте экспорт.\n\n'
      'Удалить всё?';
  static const deleteConfirm = 'Удалить';
  static const exportDone = 'Файл сохранён';
  static const exportFailed = 'Не удалось сохранить файл';
  static const importFailed = 'Не удалось прочитать файл';
  static const importDone = 'Импорт завершён';
  static const importNothingNew = 'Новых данных нет — всё уже было в приложении.';
  static const deleteDone = 'Данные удалены';
  static const addedIngredients = 'Ингредиентов';
  static const addedTools = 'Инвентаря';
  static const addedTypes = 'Типов блюд';
  static const addedRecipes = 'Рецептов';
  static const addedFridge = 'Продуктов в холодильнике';
  static const addedOwnedTools = 'Отметок инвентаря';
  static const settingsRestored = 'Настройки восстановлены';
}
