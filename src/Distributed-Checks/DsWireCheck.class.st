"
I am the pool in `checks/machines/wire.sh`, which looks at the network between two machines, and attacks what goes through it.

	""A job that moves words that are easy to find: in its data, in its code and in its answer""
	DsWireCheck new
		listenOn: 7077 secret: aSecret;
		moveMarks.

	""A task that waits for a worker, while the script attacks each one that comes""
	DsWireCheck new
		listenOn: 7077 secret: aSecret;
		waitForHonestWorker
"
Class {
	#name : 'DsWireCheck',
	#superclass : 'Object',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Checks-Failures',
	#package : 'Distributed-Checks',
	#tag : 'Failures'
}

{ #category : 'initialization' }
DsWireCheck >> initialize [

	super initialize.
	pool := DsPool new
		        memoryLimit: 512 * 1024 * 1024;
		        lossLimit: 100;
		        yourself
]

{ #category : 'accessing' }
DsWireCheck >> listenOn: aPort secret: aSecret [

	pool listenOn: '0.0.0.0' port: aPort secret: aSecret
]

{ #category : 'accessing' }
DsWireCheck >> listenUnprotectedOn: aPort secret: aSecret [
	"To see that the script finds the words when they can be read."

	pool listenUnprotectedOn: '0.0.0.0' port: aPort secret: aSecret
]

{ #category : 'running' }
DsWireCheck >> moveMarks [
	"One worker is here and one on the other machine. The words go to them, from one to the other, and come back."

	^ self runWith: 1 while: [
			  | words groups |
			  pool waitForWorkers: 2 within: 3 minutes.
			  words := (1 to: 2000) collect: [ :each | 'mark-of-the-data-' , each printString ].
			  groups := ((pool partition: words into: 8) collect: [ :each | each hash \\ 100 -> (each , ' mark-of-the-code') ]) groupByKey
				            asDictionary.
			  self assert: (groups values sum: [ :each | each size ]) = 2000.
			  groups do: [ :group | self assert: (group allSatisfy: [ :each | each endsWith: 'mark-of-the-code' ]) ].
			  'The job moved its words' ]
]

{ #category : 'private' }
DsWireCheck >> runWith: count while: aBlock [

	pool
		workerCount: count;
		start.
	^ aBlock ensure: [ pool stop ]
]

{ #category : 'running' }
DsWireCheck >> waitForHonestWorker [
	"The task is large, so that the script knows it on the network, and one record of TLS does not hold it. It leaves a file where it runs."

	^ self runWith: 0 while: [
			  | load task |
			  load := String new: 40000 withAll: $x.
			  task := pool
				          submit: [ :text |
						          '/work/ran' asFileReference ensureCreateFile.
						          text size ]
				          with: load.
			  self assert: task value = load size.
			  String streamContents: [ :stream |
					  stream nextPutAll: 'The task ran, at last. Before that:'.
					  pool refusals , pool lostWorkers do: [ :each |
							  stream
								  lf;
								  nextPutAll: each ] ] ]
]
