"
I write all the elements of a task to one file, in their order. The job then brings the file to the pool.

	DsSaveOutput new label
"
Class {
	#name : 'DsSaveOutput',
	#superclass : 'DsSpreadOutput',
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'initialization' }
DsSaveOutput >> initialize [

	super initialize.
	self setPartitionCount: 1 combiner: nil.
	self hasFixedOrder: true
]

{ #category : 'accessing' }
DsSaveOutput >> label [

	^ 'save in files of the pool'
]
