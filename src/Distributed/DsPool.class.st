"
I am a pool of workers: images that stay alive between tasks, each in its own process of the operating system.

	pool := DsPool workers: 4.
	(pool submit: [ 1000 factorial ]) value.
	(pool submit: [ :a :b | a + b ] withArguments: #( 1 2 )) value.
	pool stop

Before I start, one can choose more:

	pool := DsPool new
		workerCount: 4;
		memoryLimit: 1024 * 1024 * 1024;
		start

A worker runs one task at a time. The others wait here, in the order they came. When a worker is lost, another one takes its place and its task runs again, up to #lossLimit times.

My workers on this machine are copies of this image. When code changes here, I replace them by new copies before the next task.

I end with this image. When it is killed, my workers see it, end themselves and remove my directory.

One process of mine, the dispatcher, changes everything I hold. The others leave it blocks (#dispatch:), so that no lock is needed.
"
Class {
	#name : 'DsPool',
	#superclass : 'Object',
	#instVars : [
		'workerCount',
		'memoryLimit',
		'silenceLimit',
		'lossLimit',
		'imageFile',
		'isRunning',
		'directory',
		'launcher',
		'listeners',
		'events',
		'dispatcher',
		'ticker',
		'workers',
		'waiting',
		'nextId',
		'workerNumber',
		'failedStarts',
		'lastTick',
		'lostWorkers',
		'poller',
		'jobs',
		'partitionCount',
		'taskTimeLimit',
		'jobNumber',
		'secondAttempts',
		'joinAddress',
		'joinPort',
		'joinSecret',
		'comparedPackages',
		'codePrints',
		'comparing',
		'parentDirectory',
		'aloneSince',
		'joinEncrypts',
		'kept',
		'keptMemory',
		'codeNumber',
		'dataServer',
		'switching',
		'leftovers'
	],
	#classVars : [
		'Running'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsPool class >> forgetRunning [
	"In a copy of the image, the pools belong to the image that was copied."

	Running := nil
]

{ #category : 'class initialization' }
DsPool class >> initialize [

	SessionManager default registerUserClassNamed: self name
]

{ #category : 'accessing' }
DsPool class >> running [
	"The pools that run in this image."

	^ Running ifNil: [ Running := OrderedCollection new ]
]

{ #category : 'system startup' }
DsPool class >> shutDown: isQuitting [
	"The workers end with the image. A snapshot of an image that goes on leaves them alone."

	isQuitting ifTrue: [ self running copy do: [ :each | each stop ] ]
]

{ #category : 'system startup' }
DsPool class >> startUp: isStarting [
	"An image that was saved while a pool ran starts without its workers."

	isStarting ifTrue: [
			self running copy do: [ :each | each abandon ].
			self forgetRunning ]
]

{ #category : 'instance creation' }
DsPool class >> workers: anInteger [
	"Answer a pool that runs, with this many workers on this machine."

	^ self new
		  workerCount: anInteger;
		  start;
		  yourself
]

{ #category : 'instance creation' }
DsPool class >> workers: anInteger do: aBlock [
	"Evaluate the block with a pool, which is stopped afterwards, also when a time limit or #terminate stops the process that waits. Answer what the block answers."

	| pool |
	^ DsUndisturbed
		  evaluate: [
				  pool := self new
					          workerCount: anInteger;
					          yourself.
				  pool start.
				  aBlock value: pool ]
		  thenAlways: [ pool ifNotNil: [ pool stop ] ]
]

{ #category : 'starting and stopping' }
DsPool >> abandon [
	"The processes of my workers are not mine: I was saved with the image, and it starts again. Nobody holds my lock any more."

	switching := DsLock new.
	self leaveWorkers: 'The image was started again, and the workers of the pool are gone'
]

{ #category : 'private - workers' }
DsPool >> accept: aWorker [
	"From now on the worker gets tasks."

	failedStarts := 0.
	aWorker mustCompare: false.
	self sendKeptMemoryTo: { aWorker }.
	self sendPlaces
]

{ #category : 'jobs' }
DsPool >> addJob: aJob [
	"Give the job its number. The last jobs are kept, to look at."

	self ask: [
			jobNumber := jobNumber + 1.
			jobs size >= 20 ifTrue: [ jobs removeFirst ].
			aJob number: jobNumber.
			jobs add: aJob ]
]

{ #category : 'kept' }
DsPool >> addKept: aKept [
	"From now on I tell it what the workers keep of it."

	self changeKept: [ kept add: aKept ]
]

{ #category : 'private' }
DsPool >> ask: aBlock [
	"Have the dispatcher evaluate the block, and wait for what it answers."

	| answered result |
	answered := Semaphore new.
	self dispatch: [
			result := aBlock value.
			answered signal ].
	[ answered waitTimeoutMilliseconds: 1000 ] whileTrue: [ isRunning ifFalse: [ DsError signal: 'The pool was stopped' ] ].
	^ result
]

{ #category : 'private - dispatcher' }
DsPool >> assign [
	"Give the waiting tasks to the idle workers, in their order. A task whose data is kept waits a moment for a worker that has it."

	| free index |
	(isRunning not or: [ waiting isEmpty ]) ifTrue: [ ^ self ].
	self renewOutdated.
	self compareCode.
	free := workers select: [ :each | each isFree ].
	index := 1.
	[ free isEmpty or: [ index > waiting size ] ] whileFalse: [
			| task |
			task := waiting at: index.
			(task workerAmong: free of: workers) ifNil: [ index := index + 1 ] ifNotNil: [ :worker |
					waiting removeAt: index.
					self give: task to: worker.
					worker isFree ifFalse: [ free remove: worker ] ] ]
]

{ #category : 'private' }
DsPool >> begin [
	"I count as running before anything can arrive, and what arrives early waits for the dispatcher."

	directory := self newDirectory.
	events := DsQueue new.
	leftovers := Dictionary new.
	isRunning := true.
	[ self open ]
		on: Error
		do: [ :error |
				self leaveWorkers: 'The pool could not start'.
				self removeDirectory.
				error pass ].
	self class running add: self.
	self dispatch: [ self fillWorkers ]
]

{ #category : 'saving' }
DsPool >> bring: aStored to: aFile with: aFetcher [
	"Have the file of a task on this machine. Answer whether that worked: the worker that wrote it may be gone."

	aStored path ifNil: [ ^ true ].
	aStored storage = self storage ifFalse: [
			aFetcher places: (self ask: [ self places ]) poolHost: launcher localHost.
			^ aFetcher
				  copy: aStored path
				  of: aStored storage
				  size: aStored bytes
				  to: aFile ].
	DsSystem current insist: [ aStored path asFileReference moveTo: aFile ].
	^ true
]

{ #category : 'tasks' }
DsPool >> cancel: aFuture [
	"Stop the attempts of a task whose future has ended."

	self dispatch: [
			waiting removeAllSuchThat: [ :each | each future == aFuture ].
			self runningAttempts do: [ :each | each task future == aFuture ifTrue: [ each stop ] ] ]
]

{ #category : 'private - kept' }
DsPool >> changeKept: aBlock [
	"The dispatcher changes what I hold, when there is one."

	isRunning
		ifTrue: [ self dispatch: aBlock ]
		ifFalse: aBlock
]

{ #category : 'private - workers' }
DsPool >> check: aWorker [
	"Look for what no message tells: silence, a task over its limit, a worker that does not stop its task."

	| attempt |
	aWorker isStarting ifTrue: [
			aWorker hasEnded ifTrue: [ ^ self worker: aWorker isLostBecause: 'It ended before it had connected' ].
			aWorker secondsOfSilence > 60 ifTrue: [ self worker: aWorker isLostBecause: 'It did not connect within a minute' ].
			^ self ].
	aWorker secondsOfSilence > silenceLimit asSeconds ifTrue: [
		^ self worker: aWorker isLostBecause: 'It said nothing for ' , silenceLimit humanReadablePrintString ].
	attempt := aWorker attempt ifNil: [ ^ self ].
	attempt isStopped
		ifTrue: [
		attempt secondsSinceStop > 5 ifTrue: [ self worker: aWorker isLostBecause: 'It did not stop a task that was cancelled' ] ]
		ifFalse: [ attempt isTooLong ifTrue: [ self stopTooLong: attempt ] ]
]

{ #category : 'private - workers' }
DsPool >> checkThatSomeoneWorks [
	"A pool that only has workers of other machines cannot start one. Tasks wait a minute for one to join, and then fail."

	(workerCount = 0 and: [ workers isEmpty and: [ waiting isNotEmpty ] ]) ifFalse: [ ^ aloneSince := nil ].
	aloneSince ifNil: [ aloneSince := Time millisecondClockValue ].
	Time millisecondClockValue - aloneSince > 60000 ifTrue: [
			aloneSince := nil.
			self failToStart ]
]

{ #category : 'private - code' }
DsPool >> codeChanged: anAnnouncement [
	"The workers have the code from before this change. Many changes may come one after the other: only the next task needs to know. What is kept was made by the old code."

	DsUndisturbed value: [
			codeNumber := codeNumber + 1.
			self dispatch: [ self forgetCode ] ]
]

{ #category : 'private - code' }
DsPool >> codeNumber [
	"Another one each time that code has changed here."

	^ codeNumber
]

{ #category : 'private - code' }
DsPool >> compareCode [
	"A worker that was not copied from this image must have the same code. Reading the code of this image takes some seconds, in a process that nobody waits for."

	| token |
	(comparing isNil and: [ workers anySatisfy: [ :each | each mustCompare ] ]) ifFalse: [ ^ self ].
	codePrints ifNotNil: [ ^ self compareCodeWith: codePrints ].
	token := Object new.
	comparing := token.
	[
		| prints |
		prints := DsCodePrints ofThisImage.
		self dispatch: [
				comparing == token ifTrue: [
						comparing := nil.
						codePrints := prints.
						self compareCodeWith: prints ] ] ] forkAt: Processor userBackgroundPriority named: 'Reader of the code of a pool'
]

{ #category : 'private - code' }
DsPool >> compareCodeWith: prints [

	workers select: [ :each | each mustCompare ] thenDo: [ :each |
			| reason |
			reason := self reasonToRefuse: each with: prints.
			reason ifNil: [ self accept: each ] ifNotNil: [ self refuse: each because: reason ] ].
	self assign
]

{ #category : 'settings' }
DsPool >> comparedPackages: aBlock [
	"A worker of another machine is refused when a package that it has too has other code there. The block gets the name of a package and answers whether that matters. By default all of them do."

	comparedPackages := aBlock
]

{ #category : 'private - workers' }
DsPool >> connected: aConnection as: aRole name: aName [

	| worker |
	worker := workers detect: [ :each | each name = aName and: [ each isStarting ] ] ifNone: [
			          aConnection close.
			          ^ self ].
	worker connect: aConnection as: aRole
]

{ #category : 'collections' }
DsPool >> csv: aPath [
	"Answer the rows of a CSV file with commas and without a header, or of all the files of a directory. A row is an array of strings."

	^ self csv: aPath format: DsCsvFormat new
]

{ #category : 'collections' }
DsPool >> csv: aPath format: aFormat [

	| lines |
	lines := self linesOf: aPath encoding: aFormat encoding skippingFirst: aFormat hasHeader.
	^ DsCollection pool: self node: (DsStepNode input: lines node step: (DsCsvStep format: aFormat))
]

{ #category : 'collections' }
DsPool >> cut: aCollection in: count [
	"Answer the intervals of the indexes of each piece. Their sizes differ by one at most."

	| size |
	size := aCollection size.
	^ (1 to: count) collect: [ :index | size * (index - 1) // count + 1 to: size * index // count ]
]

{ #category : 'accessing' }
DsPool >> directory [
	"Where the workers of this machine write. It exists while I run."

	^ directory
]

{ #category : 'private - dispatcher' }
DsPool >> dispatch: aBlock [
	"Have the dispatcher evaluate the block, after those that came before."

	events nextPut: aBlock
]

{ #category : 'private - kept' }
DsPool >> dropKept: id [
	"Leave nothing of it, in memory or in files. A worker does it when it reads this, which may be after I do."

	workers do: [ :each | each send: #drop id: id ].
	DsKeptStore removeDirectory: directory / (DsKeptStore directoryNameOf: id)
]

{ #category : 'private' }
DsPool >> end [
	"The dispatcher ends what it does first. What others left for it after that I evaluate myself, so that nobody waits for an answer that never comes."

	| processes |
	isRunning := false.
	self class running remove: self ifAbsent: [ ].
	self waitForDispatcher.
	self stopProcesses.
	workers do: [ :each | each quit ].
	processes := workers collect: [ :each | each process ] thenSelect: [ :each | each isNotNil ].
	self waitForEndOf: processes.
	workers do: [ :each | each giveUp ].
	self waitForEndOf: processes.
	events takeAll do: [ :each | self runEvent: each ].
	self failAll: 'The pool was stopped'.
	workers := OrderedCollection new.
	launcher close.
	self removeDirectory
]

{ #category : 'private' }
DsPool >> failAll: aString [
	"The workers are gone."

	(workers collect: [ :each | each attempt ] thenSelect: [ :each | each isNotNil ]) do: [ :each | waiting add: each task ].
	waiting do: [ :each |
			each future fail: (DsCancelled new
					 messageText: aString;
					 yourself) ].
	waiting := OrderedCollection new.
	kept do: [ :each | each clear ]
]

{ #category : 'private - workers' }
DsPool >> failToStart [
	"No worker starts: whoever waits must know. The next task tries again."

	| reason |
	failedStarts := 0.
	reason := lostWorkers ifEmpty: [ 'None has joined' ] ifNotEmpty: [ 'The last one: ' , lostWorkers last ].
	waiting do: [ :each |
			each future fail: (DsWorkersLost new
					 messageText: 'There is no worker, and none starts. ' , reason;
					 yourself) ].
	waiting := OrderedCollection new
]

{ #category : 'private - workers' }
DsPool >> fillWorkers [
	"Start the workers that are missing on this machine."

	isRunning ifFalse: [ ^ self ].
	workerCount - (workers count: [ :each | each isLocal ]) timesRepeat: [ self startWorker ]
]

{ #category : 'private - code' }
DsPool >> forgetCode [

	codePrints := nil.
	comparing := nil.
	launcher forgetCopy.
	kept do: [ :each | each isPlanned ifTrue: [ self dropKept: each renew ] ].
	workers do: [ :each |
			(each isCopy or: [ each isStarting and: [ imageFile isNil and: [ each isLocal ] ] ])
				ifTrue: [ each isOutdated: true ]
				ifFalse: [ each isStarting ifFalse: [ each mustCompare: true ] ] ]
]

{ #category : 'kept' }
DsPool >> forgetKept: aKept [
	"It was dropped."

	self changeKept: [
			kept remove: aKept ifAbsent: [ ].
			isRunning ifTrue: [ self dropKept: aKept id ] ]
]

{ #category : 'kept' }
DsPool >> forgetKept: id index: index in: aPlace [
	"A worker did not find this partition in the memory of the one at the place."

	self ask: [ kept do: [ :each | each id = id ifTrue: [ each forget: index in: aPlace ] ] ]
]

{ #category : 'kept' }
DsPool >> forgetKeptIn: aStorage path: aPathOrNil [
	"The file is lost, or all of the storage. Answer whether something was kept there."

	^ self ask: [
			  | touched |
			  touched := kept select: [ :each | each isIn: aStorage path: aPathOrNil ].
			  touched do: [ :each | each forgetStorage: aStorage path: aPathOrNil ].
			  touched isNotEmpty ]
]

{ #category : 'programs' }
DsPool >> forgetProgram: aProgram [

	self dispatch: [ workers do: [ :each | each forgetProgram: aProgram ] ]
]

{ #category : 'private - dispatcher' }
DsPool >> give: aTask to: aWorker [

	| attempt |
	aTask isDone ifTrue: [ ^ self ].
	attempt := DsAttempt id: self newId task: aTask worker: aWorker.
	aTask addAttempt: attempt.
	aWorker run: attempt
]

{ #category : 'private - workers' }
DsPool >> hasFailedToStart [

	^ failedStarts >= (workerCount max: 3)
]

{ #category : 'settings' }
DsPool >> imageFile: aFileReference [
	"Start the workers from this image instead of a copy of the running one. It must have the same code."

	imageFile := aFileReference
]

{ #category : 'jobs' }
DsPool >> inBackground: aBlock [
	"Evaluate the block in a process of this image and answer the DsFuture of its value. For a job, when one does not want to wait for it."

	^ DsBackground new
		  start: aBlock priority: Processor userBackgroundPriority;
		  yourself
]

{ #category : 'initialization' }
DsPool >> initialize [

	super initialize.
	workerCount := 2.
	memoryLimit := 1024 * 1024 * 1024.
	silenceLimit := 20 seconds.
	lossLimit := 3.
	isRunning := false.
	switching := DsLock new.
	workers := OrderedCollection new.
	waiting := OrderedCollection new.
	listeners := OrderedCollection new.
	lostWorkers := OrderedCollection new.
	jobs := OrderedCollection new.
	kept := OrderedCollection new.
	leftovers := Dictionary new.
	nextId := 0.
	workerNumber := 0.
	jobNumber := 0.
	codeNumber := 0.
	failedStarts := 0.
	secondAttempts := 0
]

{ #category : 'inspector' }
DsPool >> inspectionJobs: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Jobs'>
	^ DsUserInterface
		  tableOf: [ self jobs asArray reversed ]
		  columns: {
				  {
					  'Job'.
					  [ :job | job number ] }.
				  {
					  'State'.
					  [ :job | job state ] }.
				  {
					  'Done'.
					  [ :job | job progress ].
					  [ :progress | (progress * 100) truncated printString , ' %' ] }.
				  (DsJobReport seconds: [ :job | job seconds ] titled: 'Time').
				  {
					  'Stages'.
					  [ :job | job stages size ] }.
				  {
					  'Began'.
					  [ :job | job startedAt ].
					  [ :date | date asTime print24 ] }.
				  {
					  'From'.
					  [ :job | job stages first label ] } }
		  for: self newestJob
		  builder: aBuilder
]

{ #category : 'inspector' }
DsPool >> inspectionKept: aBuilder [

	<inspectorPresentationOrder: 2 title: 'Kept'>
	^ DsUserInterface
		  tableOf: [ kept asArray ]
		  columns: {
				  {
					  'Partitions'.
					  [ :each | each countText ] }.
				  {
					  'Records'.
					  [ :each | each rows ] }.
				  (DsJobReport bytes: [ :each | each memoryBytes ] titled: 'In memory').
				  (DsJobReport bytes: [ :each | each diskBytes ] titled: 'On disk').
				  {
					  'Uses'.
					  [ :each | each uses ] }.
				  {
					  'Skew'.
					  [ :each | each skew ratio ].
					  [ :ratio | DsSkew textOfRatio: ratio ] }.
				  {
					  'Collection'.
					  [ :each | each title ] } }
		  for: self newestJob
		  builder: aBuilder
]

{ #category : 'inspector' }
DsPool >> inspectionWorkers: aBuilder [

	<inspectorPresentationOrder: 1 title: 'Workers'>
	^ DsUserInterface
		  tableOf: [ self workers asArray ]
		  columns: {
				  {
					  'Worker'.
					  [ :worker | worker name ] }.
				  {
					  'State'.
					  [ :worker | worker state ] }.
				  {
					  'Tasks'.
					  [ :worker | worker taskCount ] }.
				  (DsJobReport bytes: [ :worker | worker memory ] titled: 'Memory').
				  (DsJobReport bytes: [ :worker | worker peakMemory ] titled: 'Most memory').
				  (DsJobReport bytes: [ :worker | self keptBytesOf: worker ] titled: 'Kept').
				  {
					  'Place'.
					  [ :worker | worker placeText ] } }
		  for: self newestJob
		  builder: aBuilder
]

{ #category : 'testing' }
DsPool >> isRunning [

	^ isRunning
]

{ #category : 'jobs' }
DsPool >> jobs [
	"The last jobs, the newest at the end."

	^ jobs copy
]

{ #category : 'private' }
DsPool >> joinHandshake [

	^ DsHandshake secret: joinSecret encrypts: joinEncrypts
]

{ #category : 'accessing' }
DsPool >> joinPort [
	"The port where the workers of other machines connect, or nil."

	^ isRunning & joinSecret isNotNil ifTrue: [ listeners last port ]
]

{ #category : 'private - workers' }
DsPool >> joined: aConnection as: aRole name: aName [
	"A worker of another machine. It opens two connections, one after the other."

	| worker |
	(#( 'send' 'receive' ) includes: aRole) ifFalse: [ ^ aConnection close ].
	worker := workers
		          detect: [ :each | each name = aName and: [ each isStarting and: [ each isLocal not ] ] ]
		          ifNone: [ workers add: (DsWorkerProxy pool: self name: aName process: nil) ].
	worker connect: aConnection as: aRole
]

{ #category : 'kept' }
DsPool >> kept [
	"What is known of each collection that keeps its partitions: a DsKept, until it is dropped."

	^ kept copy
]

{ #category : 'kept' }
DsPool >> keptBytesOf: aWorker [
	"How much memory it uses for all that is kept."

	^ kept asArray inject: 0 into: [ :sum :each | sum + (each bytesIn: aWorker) ]
]

{ #category : 'settings' }
DsPool >> keptMemory [

	^ keptMemory
]

{ #category : 'settings' }
DsPool >> keptMemory: bytesOrNil [
	"How much memory one worker may use for the partitions that it keeps, of all collections together. With nil, the default, it is a third of what the copy of this image leaves of #memoryLimit. 0 keeps nothing in memory.
	When I run already, the workers put away at once what is over the limit."

	DsUndisturbed value: [
			keptMemory := bytesOrNil.
			isRunning ifTrue: [ self dispatch: [ self sendKeptMemoryTo: workers ] ] ]
]

{ #category : 'kept' }
DsPool >> keptReport [
	"Answer a text with a line for each collection that keeps its partitions: how much of it is in memory and on disk, and how often it was used. #kept answers what tells more of each."

	^ DsKeptReport textOfAll: kept asArray
]

{ #category : 'private' }
DsPool >> leaveWorkers: aString [

	isRunning := false.
	self stopProcesses.
	self failAll: aString.
	workers := OrderedCollection new
]

{ #category : 'collections' }
DsPool >> linesOf: aPath [
	"Answer the lines of a UTF-8 text file, or of all the files of a directory but those whose name begins with . or _. The workers read them, each its own pieces: the file must be there under the same name for all of them."

	^ self linesOf: aPath encoding: nil
]

{ #category : 'collections' }
DsPool >> linesOf: aPath encoding: aString [
	"The encoding is a name such as #latin1, or nil for UTF-8. It must be one where a byte 10 is the end of a line and nothing else: UTF-16 is not."

	^ self linesOf: aPath encoding: aString skippingFirst: false
]

{ #category : 'collections' }
DsPool >> linesOf: aPath encoding: anEncoding skippingFirst: skipsFirst [

	| file files pieceSize pieces |
	file := aPath asFileReference asAbsolute.
	file exists ifFalse: [ DsError signal: 'There is no file ' , file fullName ].
	files := file isDirectory
		         ifTrue: [
		         (file files reject: [ :each | '._' includes: each basename first ]) sorted: [ :a :b | a basename <= b basename ] ]
		         ifFalse: [ { file } ].
	files := files collect: [ :each | each -> each size ].
	pieceSize := self pieceSizeFor: (files sum: [ :each | each value ]).
	pieces := files flatCollect: [ :each |
			          (0 to: each value - 1 by: pieceSize) collect: [ :start |
					          (DsTextPiece path: each key distributedLocation from: start to: start + pieceSize)
						          encoding: anEncoding;
						          skipsFirstLine: skipsFirst;
						          yourself ] ].
	^ DsCollection pool: self node: (DsSource label: 'lines of ' , file distributedLocation displayString pieces: pieces)
]

{ #category : 'settings' }
DsPool >> listenOn: anAddress port: anInteger secret: aSecret [
	"Let workers of other machines join, before I start. The address is one of this machine, as #[ 192 168 1 10 ] or '192.168.1.10', and '0.0.0.0' is all of them. All that goes between the machines is encrypted, and both sides prove that they know the secret. Who knows it can run any code here and in the workers."

	self
		listenOn: anAddress
		port: anInteger
		secret: aSecret
		encrypts: true
]

{ #category : 'private' }
DsPool >> listenOn: anAddress port: anInteger secret: aSecret encrypts: aBoolean [

	joinAddress := anAddress isString
		               ifTrue: [ ((anAddress substrings: '.') collect: [ :each | each asInteger ]) asByteArray ]
		               ifFalse: [ anAddress ].
	joinPort := anInteger.
	joinSecret := aSecret.
	joinEncrypts := aBoolean
]

{ #category : 'settings' }
DsPool >> listenUnprotectedOn: anAddress port: anInteger secret: aSecret [
	"As #listenOn:port:secret:, but nothing is encrypted: who sees the network can read the data and the code, and who can change what goes through it can run any code here. Only for a network that is protected in another way. The workers must be started with --unprotected."

	self
		listenOn: anAddress
		port: anInteger
		secret: aSecret
		encrypts: false
]

{ #category : 'settings' }
DsPool >> lossLimit [

	^ lossLimit
]

{ #category : 'settings' }
DsPool >> lossLimit: anInteger [
	"A task whose worker was lost this many times is not tried again."

	lossLimit := anInteger
]

{ #category : 'private - dispatcher' }
DsPool >> lost: anAttempt because: aString [

	| task |
	task := anAttempt task.
	task removeAttempt: anAttempt.
	(task isDone or: [ anAttempt isStopped ]) ifTrue: [ ^ self ].
	task addLoss: aString.
	task losses size >= lossLimit ifTrue: [
			^ task future fail: (DsWorkersLost new
					   messageText: (String streamContents: [ :stream |
									    stream
										    nextPutAll: 'The task ';
										    nextPutAll: task label;
										    nextPutAll: ' lost each of the ';
										    print: task losses size;
										    nextPutAll: ' workers that ran it. It is not tried again.'.
									    task losses do: [ :each |
											    stream
												    cr;
												    nextPutAll: each ] ]);
					   yourself) ].
	task attempts ifEmpty: [ waiting addFirst: task ]
]

{ #category : 'accessing' }
DsPool >> lostWorkers [
	"The text of each loss of a worker: its name, the reason, and the last lines it printed."

	^ lostWorkers copy
]

{ #category : 'settings' }
DsPool >> memoryLimit [

	^ memoryLimit
]

{ #category : 'settings' }
DsPool >> memoryLimit: bytes [
	"The memory that one worker may use, all included. A task that needs more fails. It must hold a copy of this image."

	memoryLimit := bytes
]

{ #category : 'saving' }
DsPool >> newDataFetcher [
	"It reads the files that workers of other machines wrote."

	^ DsDataFetcher handshake: (joinSecret ifNotNil: [ self joinHandshake ]) name: 'pool'
]

{ #category : 'private' }
DsPool >> newDirectory [

	^ DsPoolDirectory createIn: (parentDirectory ifNil: [ FileLocator temp asFileReference ])
]

{ #category : 'private - dispatcher' }
DsPool >> newId [

	^ nextId := nextId + 1 \\ (1 << 32)
]

{ #category : 'inspector' }
DsPool >> newestJob [

	| current |
	current := self jobs.
	^ current ifNotEmpty: [ current last ] ifEmpty: [ nil ]
]

{ #category : 'private' }
DsPool >> open [

	self openNetwork.
	lastTick := Time millisecondClockValue.
	dispatcher := [ self runEvents ] forkAt: Processor userInterruptPriority named: 'Dispatcher of a pool'.
	ticker := [ self tickForever ] forkAt: Processor userInterruptPriority named: 'Clock of a pool'.
	self watchCode
]

{ #category : 'private' }
DsPool >> openForOtherMachines [
	"The workers of this machine let those of the others read what they have. So do I, for what was saved: there may be no worker on this machine."

	launcher dataAddress: joinAddress secret: joinSecret encrypts: joinEncrypts.
	listeners add: (DsListener
			 address: joinAddress
			 port: joinPort
			 handshake: self joinHandshake
			 do: [ :connection :role :name | self welcome: connection with: [ self joined: connection as: role name: name ] ]).
	dataServer := DsDataServer
		              storage: directory
		              address: joinAddress
		              port: 0
		              handshake: self joinHandshake
]

{ #category : 'private' }
DsPool >> openNetwork [

	| secret |
	secret := DsHandshake newSecret.
	listeners := OrderedCollection with: (DsListener
			              address: #[ 127 0 0 1 ]
			              port: 0
			              secret: secret
			              do: [ :connection :role :name |
			              self welcome: connection with: [ self connected: connection as: role name: name ] ]).
	launcher := DsLauncher
		            directory: directory
		            memory: memoryLimit
		            port: listeners first port
		            secret: secret.
	launcher
		imageFile: imageFile;
		open.
	joinSecret ifNotNil: [ self openForOtherMachines ].
	poller := DsSocketPoller new.
	poller start
]

{ #category : 'collections' }
DsPool >> partition: aCollection [
	"Answer a DsCollection of these elements, cut in #partitionCount pieces."

	^ self partition: aCollection into: self partitionCount
]

{ #category : 'collections' }
DsPool >> partition: aCollection into: count [
	"Of an interval only the bounds travel. The elements of any other collection are copied now, into arrays."

	| pieces |
	pieces := aCollection isInterval
		          ifTrue: [ (self cut: aCollection in: count) collect: [ :each | DsIntervalPiece on: aCollection indexes: each ] ]
		          ifFalse: [
				          | elements |
				          elements := aCollection asArray.
				          (self cut: elements in: count) collect: [ :each |
					          DsCollectionPiece on: (elements copyFrom: each first to: each last) ] ].
	^ DsCollection pool: self node: (DsSource
			   label: ('{1} of {2} elements' format: {
						    aCollection class name.
						    aCollection size })
			   pieces: pieces)
]

{ #category : 'accessing' }
DsPool >> partitionCount [
	"In how many partitions a collection is cut when nothing else says it: some for each worker, so that a slow one leaves the others something to do."

	^ partitionCount ifNil: [ (workers size max: workerCount) * 3 max: 1 ]
]

{ #category : 'accessing' }
DsPool >> partitionCount: anInteger [

	partitionCount := anInteger
]

{ #category : 'collections' }
DsPool >> pieceSizeFor: byteCount [
	"Enough pieces to share the work, none so small that starting its task costs more than reading it, none so large that it fills a worker."

	^ (byteCount // ((workers size max: workerCount) * 4 max: 1) max: 1024 * 1024) min: 32 * 1024 * 1024
]

{ #category : 'private - workers' }
DsPool >> places [
	"Answer from whom the workers get the files of each storage, and what one worker keeps in memory: an address and a port, or several."

	| places |
	places := Dictionary new.
	workers do: [ :each |
			each place ifNotNil: [ :place |
					(places at: each storage ifAbsentPut: [ OrderedCollection new ]) add: place.
					places at: each keptPlace put: { place } ] ].
	dataServer ifNotNil: [
			(places at: self storage ifAbsentPut: [ OrderedCollection new ]) add: {
					nil.
					dataServer port } ].
	^ places collect: [ :each | each asArray ]
]

{ #category : 'accessing' }
DsPool >> port [
	"The port where the workers of this machine connect."

	^ listeners first port
]

{ #category : 'printing' }
DsPool >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: workers size;
		nextPutAll: ' workers, ';
		nextPutAll: (isRunning
				 ifTrue: [ 'running' ]
				 ifFalse: [ 'stopped' ]);
		nextPut: $)
]

{ #category : 'jobs' }
DsPool >> programFor: anObject [
	"Answer the DsProgram of an object that several tasks need."

	^ DsProgram id: (self ask: [ self newId ]) object: anObject
]

{ #category : 'private - code' }
DsPool >> reasonToRefuse: aWorker with: prints [
	"Answer nil when the worker has the code of this image."

	| differences |
	(aWorker descriptionAt: #pharo) = SystemVersion current major ifFalse: [
			^ 'It is an image of Pharo {1}, and this one of Pharo {2}' format: {
					  (aWorker descriptionAt: #pharo).
					  SystemVersion current major } ].
	differences := prints
		               differencesWith: (DsCodePrints prints: (aWorker descriptionAt: #packages))
		               among: (comparedPackages ifNil: [ [ :name | true ] ]).
	differences ifEmpty: [ ^ nil ].
	^ String streamContents: [ :stream |
			  stream nextPutAll: 'Its code is not that of the image of the pool. These packages differ: '.
			  differences do: [ :each | stream nextPutAll: each ] separatedBy: [ stream nextPutAll: ', ' ] ]
]

{ #category : 'accessing' }
DsPool >> refusals [
	"The text of each connection that was refused."

	^ listeners flatCollect: [ :each | each refusals ]
]

{ #category : 'private - workers' }
DsPool >> refuse: aWorker because: aReason [

	| attempt |
	attempt := aWorker attempt.
	aWorker refuse: aReason.
	self remove: aWorker.
	self rememberLoss: aWorker name , ': ' , aReason.
	attempt ifNotNil: [ self lost: attempt because: aReason ].
	aWorker isLocal ifTrue: [ failedStarts := failedStarts + 1 ].
	(self hasFailedToStart or: [ workers isEmpty and: [ workerCount = 0 ] ]) ifTrue: [ ^ self failToStart ].
	self sendPlaces
]

{ #category : 'private - workers' }
DsPool >> rememberLoss: aString [

	lostWorkers size > 100 ifTrue: [ lostWorkers removeFirst ].
	lostWorkers add: aString
]

{ #category : 'private - workers' }
DsPool >> remove: aWorker [
	"With it goes what it kept in memory. The files of a worker of this machine stay: they are in the directory of all of them. Only those of collections that were dropped go: perhaps it was the one that had to remove them."

	workers remove: aWorker.
	kept do: [ :each | each forgetWorker: aWorker ].
	aWorker isLocal
		ifTrue: [ DsKeptStore removeDirectoriesIn: directory besides: (kept collect: [ :each | each id ]) ]
		ifFalse: [ kept do: [ :each | each forgetStorage: aWorker storage path: nil ] ]
]

{ #category : 'private' }
DsPool >> removeDirectory [

	DsSystem current removeWithOpenFiles: directory
]

{ #category : 'jobs' }
DsPool >> removeFilesOf: aJob [
	"Most of them go now. A task that was cancelled a moment ago may still write: the dispatcher removes what is left when such tasks have ended."

	| name programs |
	isRunning ifFalse: [ ^ self ].
	name := aJob directoryName.
	programs := aJob programs.
	[ DsSystem current insist: [ (directory / name) ensureDeleteAll ] ]
		on: Error
		do: [ :error | "A task writes in it, or has a file open" ].
	self dispatch: [
			leftovers at: name put: programs.
			self removeLeftovers ]
]

{ #category : 'jobs' }
DsPool >> removeLeftovers [
	"Remove the directories of the jobs that are over and whose tasks have ended, here and on the other machines. One with a file that is still open stays until the next time."

	(leftovers associations reject: [ :each | self runsOneOf: each value ]) do: [ :each |
			workers do: [ :worker | worker isLocal ifFalse: [ worker send: #clean id: 0 bytes: each key utf8Encoded ] ].
			(self tryToRemove: directory / each key) ifTrue: [ leftovers removeKey: each key ] ]
]

{ #category : 'private - code' }
DsPool >> renewOutdated [
	"When tasks wait, replace the idle workers that have old code. Those that run a task finish it first."

	| outdated |
	outdated := workers select: [ :each | each isOutdated and: [ each isIdle or: [ each isStarting ] ] ].
	outdated ifEmpty: [ ^ self ].
	outdated do: [ :each |
			each quit.
			each giveUp.
			self remove: each ].
	self fillWorkers
]

{ #category : 'private - dispatcher' }
DsPool >> repeatLateTasks [
	"When nothing waits, idle workers run again what is late: its worker may be slow, or hang without a word. The first answer counts."

	| free |
	waiting ifNotEmpty: [ ^ self ].
	free := workers select: [ :each | each isFree ].
	self runningAttempts do: [ :each |
			free ifEmpty: [ ^ self ].
			each task needsSecondAttempt ifTrue: [
					secondAttempts := secondAttempts + 1.
					self give: each task to: free removeFirst ] ]
]

{ #category : 'private - dispatcher' }
DsPool >> runEvent: aBlock [
	"An error in a block must not end the dispatcher, on which every task depends."

	aBlock
		on: Error
		do: [ :error |
		self rememberLoss: 'Error in the pool: ' , error description , String cr , error signalerContext stackTraceString ]
]

{ #category : 'private - dispatcher' }
DsPool >> runEvents [

	[ isRunning ] whileTrue: [ self runEvent: events next ]
]

{ #category : 'private - dispatcher' }
DsPool >> runningAttempts [

	^ workers collect: [ :each | each attempt ] thenSelect: [ :each | each isNotNil ]
]

{ #category : 'jobs' }
DsPool >> runsOneOf: programs [
	"Whether a worker runs a task with one of these programs. One that was cancelled counts until the worker has stopped it."

	^ self runningAttempts anySatisfy: [ :each | programs includes: each task program ]
]

{ #category : 'accessing' }
DsPool >> secondAttempts [
	"How many tasks were given to a second worker because they were late."

	^ secondAttempts
]

{ #category : 'private - kept' }
DsPool >> sendKeptMemoryTo: someWorkers [
	"One that is starting gets it later: see #accept:."

	| bytes |
	bytes := DsSerializer bytesOf: { keptMemory }.
	someWorkers do: [ :each | each send: #limit id: 0 bytes: bytes ]
]

{ #category : 'private - workers' }
DsPool >> sendPlaces [

	| bytes |
	bytes := DsSerializer bytesOf: self places.
	workers do: [ :each | each send: #places id: 0 bytes: bytes ]
]

{ #category : 'settings' }
DsPool >> silenceLimit [

	^ silenceLimit
]

{ #category : 'settings' }
DsPool >> silenceLimit: aDuration [
	"A worker says each second that it is there. One that says nothing for this long hangs: it is ended, and its task runs elsewhere. A primitive that takes longer looks the same."

	silenceLimit := aDuration
]

{ #category : 'starting and stopping' }
DsPool >> start [
	"When the process that starts me is stopped before I run, I stop again."

	| hasBegun isReady |
	hasBegun := isReady := false.
	DsUndisturbed
		evaluate: [
				switching critical: [
						isRunning ifFalse: [
								hasBegun := true.
								self begin ] ].
				isReady := true ]
		thenAlways: [ (hasBegun and: [ isReady not ]) ifTrue: [ self stop ] ]
]

{ #category : 'private - workers' }
DsPool >> startWorker [

	| name |
	workerNumber := workerNumber + 1.
	name := 'worker-' , workerNumber printString.
	workers add: (DsWorkerProxy pool: self name: name process: (launcher startWorker: name))
]

{ #category : 'starting and stopping' }
DsPool >> stop [
	"End the workers, cancel the tasks that have not ended, and remove every file. When the process that stops me is stopped itself, I still end as a whole."

	DsUndisturbed value: [ switching critical: [ isRunning ifTrue: [ self end ] ] ]
]

{ #category : 'private' }
DsPool >> stopProcesses [

	self class codeChangeAnnouncer unsubscribe: self.
	{
		ticker.
		dispatcher } do: [ :each | each ifNotNil: [ each terminate ] ].
	poller ifNotNil: [ poller stop ].
	listeners do: [ :each | each stop ].
	dataServer ifNotNil: [ dataServer stop ].
	dataServer := nil
]

{ #category : 'private - workers' }
DsPool >> stopTooLong: anAttempt [

	| task |
	task := anAttempt task.
	task future fail: (DsTimeLimitExceeded new
			 messageText: ('The task {1} ran longer than its limit of {2}' format: {
							  task label.
							  task timeLimit humanReadablePrintString });
			 yourself).
	task attempts do: [ :each | each stop ]
]

{ #category : 'saving' }
DsPool >> storage [
	"The name of my directory, as the workers of this machine call their storage."

	^ directory fullName
]

{ #category : 'settings' }
DsPool >> storageIn: aDirectory [
	"Where the directory for all my files is made, before I start. By default in that of the system for temporary files, which may be small, or in memory."

	parentDirectory := aDirectory asFileReference
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector [
	"Run a block without arguments in a worker. Answer the DsFuture of its value."

	^ self submit: aBlockOrSelector withArguments: #(  )
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector with: anObject [

	^ self submit: aBlockOrSelector withArguments: { anObject }
]

{ #category : 'tasks' }
DsPool >> submit: aBlockOrSelector withArguments: aCollection [
	"Run the block with these arguments in a worker, or send the selector to the first of them with the others. Answer the DsFuture of the value. Signal DsNotSendable, here and now, when something cannot be sent."

	^ self submitTask: (DsTask work: (DsCall function: aBlockOrSelector arguments: aCollection))
]

{ #category : 'tasks' }
DsPool >> submitTask: aTask [
	"When I stop meanwhile, nobody may look at the task any more: so I look once again."

	isRunning ifFalse: [ DsError signal: 'The pool does not run. Send it #start' ].
	aTask future setPool: self.
	self dispatch: [
			waiting add: aTask.
			self assign ].
	isRunning ifFalse: [
			aTask future fail: (DsCancelled new
					 messageText: 'The pool was stopped';
					 yourself) ].
	^ aTask future
]

{ #category : 'accessing' }
DsPool >> taskTimeLimit [

	^ taskTimeLimit
]

{ #category : 'accessing' }
DsPool >> taskTimeLimit: aDurationOrNil [
	"How long one task of a collection may run. Without a limit, a task that never ends keeps its worker."

	taskTimeLimit := aDurationOrNil
]

{ #category : 'private - dispatcher' }
DsPool >> tick [

	| now pause |
	now := Time millisecondClockValue.
	pause := now - lastTick / 1000.0.
	lastTick := now.
	pause > 3 ifTrue: [ workers do: [ :each | each forgive: pause ] ].
	self removeLeftovers.
	workers copy do: [ :each | self check: each ].
	workers do: [ :each | each send: #beat id: 0 ].
	self fillWorkers.
	self checkThatSomeoneWorks.
	self assign.
	self repeatLateTasks
]

{ #category : 'private - dispatcher' }
DsPool >> tickForever [

	[
		500 milliSeconds wait.
		self dispatch: [ self tick ] ] repeat
]

{ #category : 'private' }
DsPool >> tryToRemove: aDirectory [
	"Answer whether it is gone."

	^ [
		  aDirectory ensureDeleteAll.
		  true ]
		  on: Error
		  do: [ :error | false ]
]

{ #category : 'private' }
DsPool >> waitForDispatcher [
	"It may be writing a copy of the image, or evaluate a block of the user for the end of a future: so do not wait for ever."

	| end |
	self dispatch: [ "The dispatcher sees that I stop" ].
	end := Time millisecondClockValue + 30000.
	[ dispatcher isTerminated or: [ Time millisecondClockValue > end ] ] whileFalse: [ 1 milliSecond wait ]
]

{ #category : 'private' }
DsPool >> waitForEndOf: processes [
	"Wait a second at most."

	| end |
	end := Time millisecondClockValue + 1000.
	[ Time millisecondClockValue < end and: [ processes anySatisfy: [ :each | each isRunning ] ] ] whileTrue: [ 10 milliSeconds wait ]
]

{ #category : 'private' }
DsPool >> waitForTasksOf: programs [
	"Wait until no worker runs a task with one of these programs. The tasks were cancelled: a worker that does not stop its task is ended some seconds later. When I stop, my workers have ended after that."

	[ [ self ask: [ self runsOneOf: programs ] ] whileTrue: [ 5 milliSeconds wait ] ]
		on: DsError
		do: [ :error | switching critical: [ "I have stopped" ] ]
]

{ #category : 'starting and stopping' }
DsPool >> waitForWorkers: count within: aDuration [
	"Wait until that many workers can take a task. Not needed for the workers of this machine: the tasks wait for them."

	| end |
	end := DateAndTime now + aDuration.
	[ (self ask: [ workers count: [ :each | each isStarting not and: [ each mustCompare not ] ] ]) >= count ] whileFalse: [
			DateAndTime now > end ifTrue: [
				DsTimeLimitExceeded signal: 'Fewer than ' , count printString , ' workers came within ' , aDuration humanReadablePrintString ].
			50 milliSeconds wait ]
]

{ #category : 'private - code' }
DsPool >> watchCode [

	self class codeChangeAnnouncer weak when: SystemAnnouncement send: #codeChanged: to: self
]

{ #category : 'private - workers' }
DsPool >> welcome: aConnection with: aBlock [
	"The dispatcher evaluates the block, unless I have stopped: then nobody else would close the connection."

	self dispatch: [
			isRunning
				ifTrue: [ aBlock value ]
				ifFalse: [ aConnection close ] ].
	isRunning ifFalse: [ aConnection close ]
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker answered: aFrame [
	"The answer of another attempt than the one that runs is late: nobody waits for it."

	| attempt task |
	attempt := aWorker attempt.
	(attempt isNotNil and: [ attempt id = aFrame id ]) ifFalse: [ ^ self ].
	task := attempt task.
	task removeAttempt: attempt.
	aWorker endAttempt.
	aFrame kind = #result ifTrue: [ task future succeedWithBytes: aFrame bytes ].
	(aFrame kind = #failure and: [ attempt isStopped not ]) ifTrue: [
		task future fail: (DsRemoteError from: aFrame object worker: aWorker name) ].
	task isDone ifTrue: [ task attempts do: [ :each | each stop ] ]
]

{ #category : 'private - workers' }
DsPool >> worker: aWorker isLostBecause: aReason [
	"Another worker takes the place, and the task goes first in the queue, unless it has ended too many workers."

	| attempt words |
	aWorker isGone ifTrue: [ ^ self ].
	attempt := aWorker attempt.
	(attempt isNil and: [ aWorker isStarting and: [ aWorker isLocal ] ]) ifTrue: [ failedStarts := failedStarts + 1 ].
	words := aWorker lastWords.
	aWorker giveUp.
	self remove: aWorker.
	self rememberLoss: (String streamContents: [ :stream |
				 stream
					 nextPutAll: aWorker name;
					 nextPutAll: ': ';
					 nextPutAll: aReason.
				 words ifNotEmpty: [
						 stream
							 cr;
							 nextPutAll: words ] ]).
	attempt ifNotNil: [ self lost: attempt because: lostWorkers last ].
	self sendPlaces.
	self hasFailedToStart
		ifTrue: [ self failToStart ]
		ifFalse: [ self fillWorkers ].
	self assign
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker isReady: aDictionary [

	aWorker ready: aDictionary.
	aWorker mustCompare
		ifTrue: [ self compareCode ]
		ifFalse: [ self accept: aWorker ]
]

{ #category : 'private - kept' }
DsPool >> worker: aWorker keeps: changes [
	"Each change tells the id of what it is about. When nobody knows the id any more, the worker began before it was dropped."

	changes do: [ :change |
			kept
				detect: [ :each | each id = change second ]
				ifFound: [ :found |
					(found worker: aWorker changed: change) ifNotNil: [ :part | aWorker send: #discard id: 0 bytes: part path utf8Encoded ] ]
				ifNone: [ self dropKept: change second ] ]
]

{ #category : 'private - dispatcher' }
DsPool >> worker: aWorker sent: aFrame [

	aWorker isGone ifTrue: [ ^ self ].
	aFrame kind = #kept ifTrue: [ ^ self worker: aWorker keeps: aFrame object ].
	aFrame kind = #ready
		ifTrue: [ self worker: aWorker isReady: aFrame object ]
		ifFalse: [ self worker: aWorker answered: aFrame ].
	self assign
]

{ #category : 'settings' }
DsPool >> workerCount [

	^ workerCount
]

{ #category : 'settings' }
DsPool >> workerCount: anInteger [
	"How many workers run on this machine. It may be 0 when workers of other machines join."

	workerCount := anInteger
]

{ #category : 'accessing' }
DsPool >> workers [
	"The workers as they are now."

	^ workers copy
]
