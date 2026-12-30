"
I am a task that stops its pool while it is submitted: when the pool has seen that it runs, and before it gives me to its dispatcher.

	task := DsTaskAtTheEnd work: (DsCall function: #factorial arguments: #( 5 )).
	task pool: pool.
	(pool submitTask: task) error
"
Class {
	#name : 'DsTaskAtTheEnd',
	#superclass : 'DsTask',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'accessing' }
DsTaskAtTheEnd >> future [

	pool stop.
	^ super future
]

{ #category : 'accessing' }
DsTaskAtTheEnd >> pool: aPool [

	pool := aPool
]
