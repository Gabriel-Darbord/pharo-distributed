"
I measure what it costs that workers are on other machines, and that what goes to them is encrypted. My workers run on this machine, but join as those of other machines do: all that they read from each other goes through the network of this machine, which is much faster than a cable. So the cost of the encryption is seen here at its largest.

	DsEncryptionCost new report

I answer a table in Markdown. Each time is the median of five runs, in milliseconds.
"
Class {
	#name : 'DsEncryptionCost',
	#superclass : 'Object',
	#instVars : [
		'workerCount',
		'runs',
		'secret',
		'directory',
		'processes'
	],
	#category : 'Distributed-Benchmarks',
	#package : 'Distributed-Benchmarks'
}

{ #category : 'measuring' }
DsEncryptionCost >> bytesOf: jobs [
	"Single tasks are no job."

	jobs ifEmpty: [ ^ 0 ].
	^ jobs last stages inject: 0 into: [ :sum :each | sum + each counters bytesWritten ]
]

{ #category : 'cases' }
DsEncryptionCost >> cases [

	^ {
		  ('Exchange of numbers: sum 4000000 numbers by 1000000 keys' -> [ :pool | self sumByKeyIn: pool ]).
		  ('Exchange of texts: sort 1000000 texts of 100 characters' -> [ :pool | self sortTextsIn: pool ]).
		  ('Small tasks: 1000 tasks, one after the other' -> [ :pool | self smallTasksIn: pool ]) }
]

{ #category : 'initialization' }
DsEncryptionCost >> initialize [

	super initialize.
	workerCount := 4.
	runs := 5
]

{ #category : 'measuring' }
DsEncryptionCost >> measureIn: aPool [
	"For each case, the milliseconds, and the bytes that each of its runs wrote for other workers."

	^ self cases collect: [ :each |
			  | milliseconds before |
			  before := aPool jobs asArray.
			  each value value: aPool.
			  milliseconds := ((1 to: runs) collect: [ :run |
					                   Smalltalk garbageCollect.
					                   [ each value value: aPool ] timeToRun asMilliSeconds ]) median.
			  {
				  milliseconds asInteger.
				  (self bytesOf: (aPool jobs reject: [ :job | before includes: job ])) } ]
]

{ #category : 'measuring' }
DsEncryptionCost >> measureListening: listenSelector joining: joinSelector [

	| pool |
	secret := DsHandshake newSecret.
	processes := OrderedCollection new.
	directory := DsPoolDirectory create.
	pool := DsPool new
		        workerCount: 0;
		        perform: listenSelector
		        with: '127.0.0.1'
		        with: 0
		        with: secret;
		        start;
		        yourself.
	^ [
		  workerCount timesRepeat: [ self startWorkerOf: pool joining: joinSelector ].
		  pool waitForWorkers: workerCount within: 1 minute.
		  self measureIn: pool ] ensure: [
			  pool stop.
			  processes do: [ :each | each kill ].
			  DsSystem current insist: [ directory ensureDeleteAll ] ]
]

{ #category : 'measuring' }
DsEncryptionCost >> measureOnOneMachine [

	^ DsPool workers: workerCount do: [ :pool | self measureIn: pool ]
]

{ #category : 'reporting' }
DsEncryptionCost >> report [

	| columns |
	columns := {
		           self measureOnOneMachine.
		           (self measureListening: #listenUnprotectedOn:port:secret: joining: #joinUnprotected:port:secret:in:dataPort:).
		           (self measureListening: #listenOn:port:secret: joining: #join:port:secret:in:dataPort:) }.
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll:
					  ('| {1} workers, ms | written for other workers | one machine | several, not encrypted | several, encrypted |' format:
							   { workerCount });
				  lf;
				  nextPutAll: '| --- | ---: | ---: | ---: | ---: |';
				  lf.
			  self cases doWithIndex: [ :each :index |
					  stream
						  nextPutAll: '| ';
						  nextPutAll: each key;
						  nextPutAll: ' | ';
						  print: (columns first at: index) second // (1024 * 1024);
						  nextPutAll: ' MB'.
					  columns do: [ :column |
							  stream
								  nextPutAll: ' | ';
								  print: (column at: index) first ].
					  stream
						  nextPutAll: ' |';
						  lf ] ]
]

{ #category : 'accessing' }
DsEncryptionCost >> runs: anInteger [

	runs := anInteger
]

{ #category : 'cases' }
DsEncryptionCost >> smallTasksIn: aPool [

	^ (1 to: 1000) inject: 0 into: [ :sum :each | sum + (aPool submit: [ :number | number * number ] with: each) value ]
]

{ #category : 'cases' }
DsEncryptionCost >> sortTextsIn: aPool [

	^ ((aPool partition: (1 to: 1000000)) collect: [ :each |
		   (each * 1103515245 + 12345 bitAnd: 16r7FFFFFFF) printPaddedWith: $0 to: 100 ]) sorted first
]

{ #category : 'measuring' }
DsEncryptionCost >> startWorkerOf: aPool joining: joinSelector [
	"A copy of this image, which joins as a worker of another machine."

	| image arguments |
	arguments := {
		             '127.0.0.1'.
		             aPool joinPort.
		             secret.
		             directory.
		             0 }.
	image := directory / ('worker-{1}.image' format: { processes size }).
	(DsImageCopy to: image onStart: [ DsWorker perform: joinSelector withArguments: arguments ]) write.
	processes add: (DsProcess
			 startImage: image
			 memory: 1024 * 1024 * 1024
			 arguments: #( 'worker' )
			 log: directory / (image basename , '.log'))
]

{ #category : 'cases' }
DsEncryptionCost >> sumByKeyIn: aPool [

	^ (((aPool partition: (1 to: 4000000)) collect: [ :each | (each * 1103515245 + 12345 bitAnd: 16r7FFFFFFF) \\ 1000000 -> each ])
		   reduceByKey: [ :a :b | a + b ]) values max
]

{ #category : 'accessing' }
DsEncryptionCost >> workerCount: anInteger [

	workerCount := anInteger
]
